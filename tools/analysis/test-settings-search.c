// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
#include "CLDSettingsSearch.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    const char *ambient = "источник цвета color source 色の種類 ambient light эмбиент video ambient palette";
    const char *bottom = "редактор нижней панели bottom bar editor tab bar editor ナビゲーションバーの編集 たぶばー編集 таббар dock";
    const char *chat = "папки чатов chat folders ちゃっとふぉるだー непрочитанные unread";

    assert(CLDSettingsSearchMatches("ambient palette", ambient));
    assert(CLDSettingsSearchMatches("palette ambient", ambient));
    assert(CLDSettingsSearchMatches("  эмбиент   color ", ambient));
    assert(CLDSettingsSearchMatches("источник 色の種類", ambient));
    assert(!CLDSettingsSearchMatches("ambient microphone", ambient));
    assert(CLDSettingsSearchMatches("tab bar", bottom));
    assert(CLDSettingsSearchMatches("たぶばー編集", bottom));
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
    assert(CLDSettingsSearchMatches("таббар", bottom));
    assert(!CLDSettingsSearchMatches("таббар unread", bottom));
    assert(CLDSettingsSearchMatches("ちゃっと ふぉるだー unread", chat));
    assert(!CLDSettingsSearchMatches("unread developer", chat));
    assert(!CLDSettingsSearchMatches("сверхдлинныйзапрос", "короткий"));
    assert(CLDSettingsSearchMatches("", NULL));
    assert(!CLDSettingsSearchMatches("settings", ""));
    assert(CLDSettingsSearchRank("фон", "затемнение фона", NULL) == 1);
    assert(CLDSettingsSearchRank("фон", "слушать речь", "на этом телефоне") == 4);
    assert(CLDSettingsSearchRank("фон", "фон background", "") == 0);
    assert(CLDSettingsSearchRank("color", "", ambient) == 3);
    assert(CLDSettingsSearchRank("ふぉるだー", chat, "") == 2);
    assert(CLDSettingsSearchRank("x", NULL, NULL) == -1);
    puts("Settings search matches independent UTF-8 terms across indexed fields.");
    return 0;
}
// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
