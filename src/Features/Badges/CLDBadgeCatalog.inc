// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

CLD_BADGE(owner, @"owner", @"crown.fill", @"team", 0xFFD65A, 0xF0932B, @"Founder", @"Основатель", @"創設者", @"Created Nox.", @"Создал Nox.", @"Noxを立ち上げた創設者に贈られる印。")
CLD_BADGE_ART(owner,
    CGContextMoveToPoint(context, 3, 5);
    CGContextAddLineToPoint(context, 6, 7);
    CGContextAddLineToPoint(context, 18, 7);
    CGContextAddLineToPoint(context, 21, 5);
    CGContextMoveToPoint(context, 4, 11);
    CGContextAddLineToPoint(context, 20, 11);
    CGContextMoveToPoint(context, 7.5, 7);
    CGContextAddLineToPoint(context, 7, 20);
    CGContextMoveToPoint(context, 16.5, 7);
    CGContextAddLineToPoint(context, 17, 20);
    CGContextMoveToPoint(context, 12, 7);
    CGContextAddLineToPoint(context, 12, 11);
)

CLD_BADGE(developer, @"developer", @"chevron.left.forwardslash.chevron.right", @"team", 0x34D399, 0x0EA5E9, @"Developer", @"Разработчик", @"開発者", @"Builds and maintains Nox.", @"Разрабатывает и поддерживает Nox.", @"Noxの開発・保守を担うメンバーに贈られる印。")
CLD_BADGE_ART(developer,
    CGContextMoveToPoint(context, 8, 7.5);
    CGContextAddLineToPoint(context, 3.5, 12);
    CGContextAddLineToPoint(context, 8, 16.5);
    CGContextMoveToPoint(context, 16, 7.5);
    CGContextAddLineToPoint(context, 20.5, 12);
    CGContextAddLineToPoint(context, 16, 16.5);
    CGContextMoveToPoint(context, 14, 5);
    CGContextAddLineToPoint(context, 10, 19);
)

CLD_BADGE(supporter, @"supporter", @"heart.fill", @"contribution", 0xFF7EB3, 0xC084FC, @"Supporter", @"Поддержка проекта", @"支援者", @"Awarded by an admin for supporting Nox.", @"Администратор выдаёт за поддержку Nox.", @"Noxを支援した人に管理者が授与する印。")
CLD_BADGE_ART(supporter,
    CGContextMoveToPoint(context, 12, 10);
    CGContextAddCurveToPoint(context, 6, 7, 7, 2, 12, 5);
    CGContextAddCurveToPoint(context, 17, 2, 18, 7, 12, 10);
    CGContextMoveToPoint(context, 13, 11);
    CGContextAddCurveToPoint(context, 15, 5, 21, 5, 20, 10);
    CGContextAddCurveToPoint(context, 23, 14, 18, 17, 13, 11);
    CGContextMoveToPoint(context, 13, 13);
    CGContextAddCurveToPoint(context, 20, 13, 21, 18, 17, 19);
    CGContextAddCurveToPoint(context, 15, 23, 10, 19, 13, 13);
    CGContextMoveToPoint(context, 11, 13);
    CGContextAddCurveToPoint(context, 14, 19, 9, 23, 7, 19);
    CGContextAddCurveToPoint(context, 3, 18, 4, 13, 11, 13);
    CGContextMoveToPoint(context, 11, 11);
    CGContextAddCurveToPoint(context, 6, 17, 1, 14, 4, 10);
    CGContextAddCurveToPoint(context, 3, 5, 9, 5, 11, 11);
)

CLD_BADGE(old, @"old", @"sun.horizon.fill", @"community", 0x60A5FA, 0x6366F1, @"Early Member", @"С первых версий", @"初期メンバー", @"Part of the community since the earliest releases.", @"В сообществе с самых первых выпусков.", @"最初期のリリースから参加している人に贈られる印。")
CLD_BADGE_ART(old,
    CGContextMoveToPoint(context, 3, 18);
    CGContextAddLineToPoint(context, 10, 8);
    CGContextAddLineToPoint(context, 12, 8);
    CGContextAddLineToPoint(context, 20, 18);
    CGContextMoveToPoint(context, 7.5, 12);
    CGContextAddLineToPoint(context, 9, 13.5);
    CGContextAddLineToPoint(context, 11, 12);
    CGContextAddLineToPoint(context, 13, 13.5);
    CGContextAddLineToPoint(context, 15, 12);
    CGContextMoveToPoint(context, 3, 21);
    CGContextAddLineToPoint(context, 21, 21);
    CGContextMoveToPoint(context, 20, 5.5);
    CGContextAddCurveToPoint(context, 20, 8.5, 15, 8.5, 15, 5.5);
    CGContextAddCurveToPoint(context, 15, 2.5, 20, 2.5, 20, 5.5);
)

CLD_BADGE(bughunter, @"bughunter", @"scope", @"contribution", 0xFB923C, 0xEF4444, @"Bug Hunter", @"Охотник за багами", @"バグハンター", @"Found and reported a reproducible issue.", @"Нашёл и описал воспроизводимую ошибку.", @"再現できる不具合を発見し、報告した人に贈られる印。")
CLD_BADGE_ART(bughunter,
    CGContextMoveToPoint(context, 20, 9);
    CGContextAddCurveToPoint(context, 20, 15.5, 8, 15.5, 8, 9);
    CGContextAddCurveToPoint(context, 8, 2.5, 20, 2.5, 20, 9);
    CGContextMoveToPoint(context, 10, 13);
    CGContextAddLineToPoint(context, 4, 20);
    CGContextMoveToPoint(context, 10.5, 7.5);
    CGContextAddLineToPoint(context, 17.5, 11);
    CGContextMoveToPoint(context, 11, 11);
    CGContextAddLineToPoint(context, 17, 7.5);
)

CLD_BADGE(qa, @"qa", @"checkmark.seal.fill", @"contribution", 0xB8ECD2, 0x47A76A, @"Build Tester", @"Тестировщик сборок", @"ビルドテスター", @"Verified a build and shared results that helped confirm a fix or catch a regression.", @"Проверил сборку и прислал результаты, которые помогли подтвердить исправление или найти регрессию.", @"ビルドを検証し、修正の確認や回帰の発見につながる結果を報告した人に贈られる印。")
CLD_BADGE_ART(qa,
    CGContextMoveToPoint(context, 6, 21);
    CGContextAddLineToPoint(context, 10, 3);
    CGContextMoveToPoint(context, 8.5, 10);
    CGContextAddLineToPoint(context, 5, 6);
    CGContextMoveToPoint(context, 8, 13);
    CGContextAddLineToPoint(context, 3.5, 11);
    CGContextMoveToPoint(context, 7, 17);
    CGContextAddLineToPoint(context, 11, 15);
    CGContextMoveToPoint(context, 12, 13);
    CGContextAddLineToPoint(context, 15, 16);
    CGContextAddLineToPoint(context, 21, 8);
)

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.

CLD_BADGE(manager, @"manager", @"checkmark.shield.fill", @"team", 0x5EEAD4, 0x3B82F6, @"Community Steward", @"Модератор сообщества", @"コミュニティ運営", @"Looks after the Nox community and moderates its Telegram chat.", @"Помогает сообществу и модерирует чат Nox в Telegram.", @"NoxのコミュニティとTelegramチャットを運営する人に贈られる印。")
CLD_BADGE_ART(manager,
    CGContextMoveToPoint(context, 5, 4);
    CGContextAddLineToPoint(context, 19, 4);
    CGContextAddLineToPoint(context, 19, 20);
    CGContextAddLineToPoint(context, 5, 20);
    CGContextClosePath(context);
    CGContextMoveToPoint(context, 12, 4);
    CGContextAddLineToPoint(context, 12, 20);
    CGContextMoveToPoint(context, 5, 9.5);
    CGContextAddLineToPoint(context, 19, 9.5);
    CGContextMoveToPoint(context, 5, 15);
    CGContextAddLineToPoint(context, 19, 15);
)

CLD_BADGE(helper, @"helper", @"paperplane.fill", @"contribution", 0xD6DEFF, 0x7C83E8, @"Contributor", @"Соавтор улучшений", @"貢献者", @"Made a contribution to Nox development.", @"Помог в разработке Nox.", @"Noxの開発に協力した人に贈られる印。")
CLD_BADGE_ART(helper,
    CGContextMoveToPoint(context, 3, 8);
    CGContextAddLineToPoint(context, 10, 11);
    CGContextAddLineToPoint(context, 12, 7);
    CGContextAddLineToPoint(context, 14, 11);
    CGContextAddLineToPoint(context, 17, 6);
    CGContextAddLineToPoint(context, 21, 8);
    CGContextAddLineToPoint(context, 18, 9);
    CGContextAddLineToPoint(context, 16, 15);
    CGContextAddLineToPoint(context, 10, 18);
    CGContextClosePath(context);
    CGContextMoveToPoint(context, 10, 11);
    CGContextAddLineToPoint(context, 13, 14);
    CGContextAddLineToPoint(context, 16, 15);
)

CLD_BADGE(idea, @"idea", @"lightbulb.fill", @"contribution", 0xFDE68A, 0xF59E0B, @"Idea Maker", @"Автор идеи", @"アイデア賞", @"Proposed an idea that became a Nox feature.", @"Предложил идею, которая стала функцией Nox.", @"Noxに採用された機能を提案した人に贈られる印。")
CLD_BADGE_ART(idea,
    CGContextMoveToPoint(context, 18.5, 12);
    CGContextAddCurveToPoint(context, 18.5, 20, 5.5, 20, 5.5, 12);
    CGContextAddCurveToPoint(context, 5.5, 4, 18.5, 4, 18.5, 12);
    CGContextMoveToPoint(context, 9, 5);
    CGContextAddLineToPoint(context, 15, 5);
    CGContextMoveToPoint(context, 9, 19);
    CGContextAddLineToPoint(context, 15, 19);
    CGContextMoveToPoint(context, 12, 19);
    CGContextAddLineToPoint(context, 12, 21);
    CGContextMoveToPoint(context, 6.5, 10);
    CGContextAddLineToPoint(context, 17.5, 10);
    CGContextMoveToPoint(context, 6.5, 14);
    CGContextAddLineToPoint(context, 17.5, 14);
)

CLD_BADGE(media, @"media", @"megaphone.fill", @"contribution", 0xFF6A88, 0xFFB45E, @"Storyteller", @"Рассказчик", @"発信者", @"Introduces Nox to others through posts or videos.", @"Рассказывает о Nox в постах и видео.", @"投稿や動画でNoxを紹介した人に贈られる印。")
CLD_BADGE_ART(media,
    CGContextMoveToPoint(context, 12, 20);
    CGContextAddLineToPoint(context, 3, 9);
    CGContextAddQuadCurveToPoint(context, 12, 0, 21, 9);
    CGContextClosePath(context);
    CGContextMoveToPoint(context, 8, 6);
    CGContextAddLineToPoint(context, 12, 20);
    CGContextAddLineToPoint(context, 16, 6);
)

CLD_BADGE(friend, @"friend", @"person.2.fill", @"community", 0x86EFAC, 0x22C55E, @"Friend of Nox", @"Друг Nox", @"Noxの友人", @"A personal distinction awarded by the founder.", @"Личный знак признания от основателя.", @"創設者が特別な感謝を込めて授与する印。")
CLD_BADGE_ART(friend,
    CGContextMoveToPoint(context, 12, 17);
    CGContextAddCurveToPoint(context, 8, 16, 3.5, 13, 3.5, 9);
    CGContextAddCurveToPoint(context, 3.5, 5.5, 8.5, 5.5, 12, 10);
    CGContextAddCurveToPoint(context, 15.5, 5.5, 20.5, 5.5, 20.5, 9);
    CGContextAddCurveToPoint(context, 20.5, 13, 16, 16, 12, 17);
    CGContextMoveToPoint(context, 8, 19.5);
    CGContextAddLineToPoint(context, 12, 16);
    CGContextAddLineToPoint(context, 16, 19.5);
)

CLD_BADGE(sweet, @"sweet", @"gift.fill", @"community", 0xFBCFE8, 0xF472B6, @"Dango", @"Данго", @"団子", @"A sweet distinction awarded by the founder.", @"Сладкий знак отличия от основателя.", @"創設者が贈る、団子をかたどった印。")
CLD_BADGE_ART(sweet,
    CGContextMoveToPoint(context, 5, 20);
    CGContextAddLineToPoint(context, 8.5, 16.5);
    CGContextMoveToPoint(context, 18.5, 6.1);
    CGContextAddLineToPoint(context, 20.5, 4);
    CGContextMoveToPoint(context, 18, 8);
    CGContextAddCurveToPoint(context, 18, 12, 12, 12, 12, 8);
    CGContextAddCurveToPoint(context, 12, 4, 18, 4, 18, 8);
    CGContextMoveToPoint(context, 14.5, 11.5);
    CGContextAddCurveToPoint(context, 14.5, 15.5, 8.5, 15.5, 8.5, 11.5);
    CGContextAddCurveToPoint(context, 8.5, 7.5, 14.5, 7.5, 14.5, 11.5);
    CGContextMoveToPoint(context, 11, 15);
    CGContextAddCurveToPoint(context, 11, 19, 5, 19, 5, 15);
    CGContextAddCurveToPoint(context, 5, 11, 11, 11, 11, 15);
)

CLD_BADGE(zhyrny, @"zhyrny", @"fork.knife", @"community", 0xFFD166, 0xF97316, @"Ramen Club", @"Рамен-клуб", @"ラーメン部", @"A playful badge awarded by the founder.", @"Шуточный бейдж от основателя.", @"創設者が遊び心で贈るラーメンの印。")
CLD_BADGE_ART(zhyrny,
    CGContextMoveToPoint(context, 4, 13);
    CGContextAddLineToPoint(context, 20, 13);
    CGContextAddQuadCurveToPoint(context, 18, 19, 12, 19);
    CGContextAddQuadCurveToPoint(context, 6, 19, 4, 13);
    CGContextMoveToPoint(context, 8, 21);
    CGContextAddLineToPoint(context, 16, 21);
    CGContextMoveToPoint(context, 6, 9);
    CGContextAddLineToPoint(context, 19, 4);
    CGContextMoveToPoint(context, 8, 11);
    CGContextAddLineToPoint(context, 21, 7);
)

// Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
