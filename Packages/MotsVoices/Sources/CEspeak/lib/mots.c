#include "CEspeak.h"
#include <espeak-ng/speak_lib.h>
#include <stdlib.h>
#include <string.h>

bool mots_espeak_start(const char *folder) {
    return espeak_Initialize(AUDIO_OUTPUT_SYNCHRONOUS, 0, folder, espeakINITIALIZE_DONT_EXIT) > 0;
}

char *mots_espeak_ipa(const char *text, const char *voice) {
    if (espeak_SetVoiceByName(voice) != EE_OK) return NULL;
    size_t length = 0;
    char *all = calloc(1, 1);
    const void *at = text;
    while (at && all) {   // one clause at a time
        const char *part = espeak_TextToPhonemes(&at, espeakCHARS_UTF8, espeakPHONEMES_IPA);
        if (!part) continue;
        size_t n = strlen(part);
        char *more = realloc(all, length + n + 2);
        if (!more) { free(all); return NULL; }
        all = more;
        if (length) all[length++] = ' ';
        memcpy(all + length, part, n + 1);
        length += n;
    }
    return all;
}
