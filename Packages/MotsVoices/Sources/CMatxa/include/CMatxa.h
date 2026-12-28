// The Matxa model, run with ONNX Runtime's C API.
#pragma once
#include <stddef.h>
#include <stdint.h>

typedef struct matxa matxa;

/// Loads the model. NULL if it fails, with the reason in `error` (at most `size` bytes).
matxa *matxa_open(const char *path, int threads, char *error, size_t size);
void matxa_close(matxa *m);
/// Speaks symbol ids: returns the number of samples (22,050 per second) and puts them in `samples`, to be
/// free()d by the caller; -1 if it fails. `pace` above 1 is slower.
long matxa_speak(matxa *m, const int64_t *ids, size_t count, int64_t speaker, float temperature, float pace,
                 float **samples, char *error, size_t size);
