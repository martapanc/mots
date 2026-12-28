// What Mots uses of espeak-ng (1.52.0, GPL 3; see COPYING). Not thread-safe: espeak-ng keeps global state.
#pragma once
#include <stdbool.h>

/// Loads the data; `folder` is the one that contains espeak-ng-data.
bool mots_espeak_start(const char *folder);
/// The IPA of a text, read with an espeak-ng voice ("ca", "ca-va"…). NULL if it fails; free() the result.
char *mots_espeak_ipa(const char *text, const char *voice);
