#include "CMatxa.h"
#include <onnxruntime/onnxruntime_c_api.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct matxa {
    const OrtApi *ort;
    OrtEnv *env;
    OrtSession *session;
    OrtMemoryInfo *memory;
};

/// Copies the reason and frees the status: true if there was an error.
static int failed(const OrtApi *ort, OrtStatus *status, char *error, size_t size) {
    if (!status) return 0;
    snprintf(error, size, "%s", ort->GetErrorMessage(status));
    ort->ReleaseStatus(status);
    return 1;
}

matxa *matxa_open(const char *path, int threads, char *error, size_t size) {
    const OrtApi *ort = OrtGetApiBase()->GetApi(ORT_API_VERSION);
    matxa *m = calloc(1, sizeof *m);
    if (!m) return NULL;
    m->ort = ort;
    OrtSessionOptions *options = NULL;
    int bad = failed(ort, ort->CreateEnv(ORT_LOGGING_LEVEL_ERROR, "mots", &m->env), error, size)
        || failed(ort, ort->CreateSessionOptions(&options), error, size)
        || failed(ort, ort->SetIntraOpNumThreads(options, threads), error, size)
        // Parallel mode with two threads skips planning which memory to reuse, which takes 5 of the 5.6 seconds of loading
        // (the model has thousands of small steps). Same sound, same speed, about the same memory.
        || failed(ort, ort->SetSessionExecutionMode(options, ORT_PARALLEL), error, size)
        || failed(ort, ort->SetInterOpNumThreads(options, 2), error, size)
        || failed(ort, ort->CreateSession(m->env, path, options, &m->session), error, size)
        || failed(ort, ort->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &m->memory), error, size);
    if (options) ort->ReleaseSessionOptions(options);
    if (bad) { matxa_close(m); return NULL; }
    return m;
}

void matxa_close(matxa *m) {
    if (!m) return;
    if (m->memory) m->ort->ReleaseMemoryInfo(m->memory);
    if (m->session) m->ort->ReleaseSession(m->session);
    if (m->env) m->ort->ReleaseEnv(m->env);
    free(m);
}

long matxa_speak(matxa *m, const int64_t *ids, size_t count, int64_t speaker, float temperature, float pace,
                 float **samples, char *error, size_t size) {
    const OrtApi *ort = m->ort;
    int64_t length = (int64_t)count;
    float scales[2] = { temperature, pace };
    const int64_t matrix[2] = { 1, length }, one[1] = { 1 }, two[1] = { 2 };
    const char *inputs[4] = { "x", "x_lengths", "scales", "spks" }, *outputs[1] = { "hfwaveform" };
    OrtValue *in[4] = { NULL }, *out = NULL;
    OrtTensorTypeAndShapeInfo *info = NULL;
    float *data = NULL;
    size_t n = 0;
    long result = -1;

    if (!failed(ort, ort->CreateTensorWithDataAsOrtValue(m->memory, (void *)ids, count * sizeof *ids, matrix, 2, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64, &in[0]), error, size)
        && !failed(ort, ort->CreateTensorWithDataAsOrtValue(m->memory, &length, sizeof length, one, 1, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64, &in[1]), error, size)
        && !failed(ort, ort->CreateTensorWithDataAsOrtValue(m->memory, scales, sizeof scales, two, 1, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &in[2]), error, size)
        && !failed(ort, ort->CreateTensorWithDataAsOrtValue(m->memory, &speaker, sizeof speaker, one, 1, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64, &in[3]), error, size)
        && !failed(ort, ort->Run(m->session, NULL, inputs, (const OrtValue *const *)in, 4, outputs, 1, &out), error, size)
        && !failed(ort, ort->GetTensorTypeAndShape(out, &info), error, size)
        && !failed(ort, ort->GetTensorShapeElementCount(info, &n), error, size)
        && !failed(ort, ort->GetTensorMutableData(out, (void **)&data), error, size)) {
        *samples = malloc(n * sizeof(float));
        if (*samples) { memcpy(*samples, data, n * sizeof(float)); result = (long)n; }
    }
    if (info) ort->ReleaseTensorTypeAndShapeInfo(info);
    if (out) ort->ReleaseValue(out);
    for (int i = 0; i < 4; i++) if (in[i]) ort->ReleaseValue(in[i]);
    return result;
}
