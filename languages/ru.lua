-- Russian localisation by Xeloses (@Savaoth [EU])
local L = function(k, v)
    ZO_CreateStringId("ARCHIVEHELPER_" .. k, v)
end

L("ADD_AVOID", "Добавить в список нежелательных") -- Add to avoid list
L("ALL_BOTH", "Все строфы и видения получены") -- All verses and visions acquired
L("ALL_VERSES", "Все строфы получены") -- All verses acquired
L("ALL_VISIONS", "Все видения получены") -- All visions acquired
L("ARC_BOSS", "Впереди То’ат Копировальщица!") -- Tho'at Replicanum next
L("AUDITOR", "Автовызов лояльного аудитора")
L("AVOID", "Нежелательные баффы") -- Avoid
L("AUDITOR_NAME", "Верный Аудитор")
L("BONUS", "Бонусные уровни") -- Bonus Levels
L("BUFF_SELECTED", "<<1>> получает [<<2>>]") -- <<1>> selected <<2>>
L("COUNT", "<<1>> из <<2>>") -- <<1>> of <<2>>
L("CROSSING_END", "Конец")
L("CROSSING_FAIL", "заклинил") -- Locked (the Levers are Locked. No-one can cross)
L(
    "CROSSING_INVALID",
    "Помощник Коварного перекрёстка может быть включен только на Коварном перекрёстке в Бесконечном архиве."
) -- The Crossing Helper can only be activated within the Treacherous Crossing in the Infinite Archive
L("CROSSING_KEY", "<<1>> налево - <<2>> направо") -- <<1>> Turn Left - <<2>> Turn Right
L("CROSSING_TITLE", "Помощник Коварного перекрёстка") -- Treacherous Crossing Helper
L(
    "CROSSING_INSTRUCTIONS",
    "Найдите переключатель, отвечающий за начало пути, и выберите его номер в соответствующем списке (1 - самый левый переключатель, 6 - самый правый). Затем, при необходимости, укажите 2й и/или последний переключатель."
) -- Find the switch corresponding to the start of the path and select it in the dropdown below (1 is the leftmost switch, 6 the rightmost). Then, if necessary, find the 2nd step or the end of the path, until only one solution remains.
L("CROSSING_NO_SOLUTIONS", "Пути не найдены") -- No Paths Found
L("CROSSING_PATHS", "Возможные пути") -- Possible Paths
L("CROSSING_SLASH", "helper")
L("CROSSING_START", "Начало")
L("CROSSING_SUCCESS", "решили головоломку") -- you Solved the Corridor Puzzle / Вы решили головоломку в коридоре
L("CYCLE_BOSS", "Впереди Босс цикла!") -- Cycle boss next
L("DEN_TIMER", "<<1[Осталось 0 сек./Осталось 1 сек./Осталось $d сек.]>>") -- <<1[0s remaining/1s remaining/$ds remaining]>>
L("DUO_CLEAR", "Clear Tracked Picks")
L("DUO_NAME", "Duo Verse & Vision Tracker")
L("DUO_PREVIEW", "Preview / Unlock Tracker Window")
L("DUO_PREVIEW_TOOLTIP", "Temporarily shows the tracker window outside the Infinite Archive so you can drag and resize it.")
L("DUO_RESET", "Reset Tracker Position & Size")
L("DUO_SHOW", "Show Duo Tracker Window")
L("DUO_SHOW_TOOLTIP", "Displays a movable, resizable overlay showing verses and visions selected by you and your duo partner inside the Infinite Archive.")
L("FABLED", "вымышленн") -- Fabled
L("FLAMESHAPER", "огненн") -- Flame-Shaper
L("FABLED_MARKER", "Ставить метки на ''Вымышленных'' врагов") -- Add Target Markers to Fabled
L("FABLED_TOOLTIP", "Эта функция не будет работать при установленном Lykeions Fabled Marker.") -- This feature will not work with Lykeions Fabled Marker addon to avoid both addons trying to mark the same things.
L("GW", "гв воришка") -- Gw the Pilferer
L("GW_MARKER", "Ставить метку на Гв Воришку") -- Add Target Marker to Gw the Pilferer
L("GW_PLAY", "Звуковое оповещение для Гв Воришки") -- Play warning when Gw has been marked
L("HAEFAL_FAIL", "пойман") -- caught
L("HAEFAL_START", "сила") -- strength
L("HAEFAL_SUCCESS", "побеждён") -- defeated
L("HERD", "соберите призрачные огни") -- Herd the Ghost Lights
L("HERD_FAIL", "достаточно") -- you Did Not Herd Enough Ghostlights / Вам не удалось собрать достаточно призрачных огней
L("HERD_SUCCESS", "удалось вернуть") -- you Successfully Returned the Ghostlights / Вам удалось вернуть призрачные огни
L("MAP_DESTOZUNOS_LIBRARY", "Библиотека Дестозуны") -- Destozuno's Library
L("MAP_ECHOING_DEN", "Гулкое логово") -- Echoing Den
L("MAP_FILERS_WING", "Крыло Архивиста") -- Filer's Wing
L("MAP_HAEFELS_BUTCHERY", "Скотобойня Хейфала") -- Haefel's Butchery
L("MAP_THEATRE_OF_WAR", "Театр войны") -- Theatre of War
L("MAP_TREACHEROUS_CROSSING", "Коварный перекрёсток") -- Treacherous Crossing
L("MARAUDER_BITTOG", "bittog") -- bittog
L("MARADEUR_GOTHMAU", "готмо") -- gothmau
L("MARADEUR_HILKARAX", "хилькаракс") -- hilkarax
L("MARAUDER_INCOMING_PLAY", "Звуковое оповещение для мародеров ") -- Play warning for incoming Marauders
L("MARAUDER_MARKER", "Ставить метки на мародеров") -- Add Target Markers to Marauders
L("MARADEUR_ULMOR", "ульмор") -- ulmor
L("MARAUDER_ZULFIMBUL", "zulfimbul") -- zulfimbul
L("PREVENT", "Предотвращать случайный выбор баффов") -- Prevent accidental buff selection
L("OPTIONAL_LIBS_CHAT", "Для отправки сообщений в чат требуется библиотека LibChatMessage.") -- Archive Helper works best with LibChatMessage installed
L("OPTIONAL_LIBS_SHARE", "Установите libGroupBroadcast для эффективной работы в группе.") -- For Duo mode to work effectively, please install libGroupBroadcast.
L(
    "PREVENT_TOOLTIP",
    "Ненадолго отключать возможность выбора баффа при открытии панели для предотвращения случайного выбора баффов."
) -- Disables the buff selection briefly when the panel opens to prevent accidental selection.
L("PROGRESS", "Прогресс достижения ''<<1>>'': осталось <<2>>.") -- <<1>> criteria advanced. <<2>> remaining.
L("PROGRESS_ACHIEVEMENT", "Прогресс достижений") -- Achievement progress
L("PROGRESS_CHAT", "Выводить в чат") -- Show in chat
L("PROGRESS_SCREEN", "Оповещение в центре экрана") -- Announce on screen
L("RANDOM", "<<1>> получает [<<2>>]") -- <<1>> received <<2>>
L("REMINDER", "Показывать напоминание о боссе") -- Show boss reminder
L("REMINDER_TOOLTIP", "При выборе строфы показывать напоминание, если на следующем уровне будет босс.") -- When selecting verses, show a reminder notice if the next stage is a boss.
L("REMINDER_QUEST", "Показывать напоминание о квестовых предметах") -- Show quest item reminder
L("REMINDER_QUEST_TEXT", "Не забудьте подобрать квестовый предмет!") -- Don't forget to pick up your quest item!
L("REMOVE_AVOID", "Убрать из списка нежелательных") -- Remove from avoid list
L("REQUIRES", "Требуется LibChatMessage.") -- Requires LibChatMessage
L("SECONDS", "сек.")
L("SHARD", "осколок то") -- Tho'at Shard
L("SHARD_MARKER", "Ставить метки на Осколки То’ат") -- Add Target Markers to Tho'at Shards
L("SHARD_IGNORE", "Игнорировать осколки до цикла 5") -- Ignore Shards outside cycle 5
L("SHOW_ECHO", "Показывать таймер в Гулком логове") -- Show timer in the Echoing Den
L("SHOW_COUNT", "Показывать кол-во книжных оболочек в Крыле Архивиста") -- Show Tomeshell count in the Filer's Wing
L(
    "SHOW_COUNT_TOOLTIP",
    "Для корректной работы в режиме группы из 2х игроков оба игрока должны установить Archive Helper и libGroupBroadcast."
) -- For Duo mode to work correctly, the other player must have this addon installed. Both players must also have libGroupBroadcast installed.
L("SHOW_CROSSING_HELPER", "Включить помошника на Коварном перекрёстке") -- Show Treacherous Crossing helper
L("SHOW_SELECTION", "Отображать выбранные баффы в чате") -- Show buff selection in group chat
L("SHOW_SELECTION_DISPLAY_NAME", "Использовать отображаемое имя")
L("SHOW_SELECTION_DISPLAY_NAME_TOOLTIP", "Использовать отображаемое имя вместо имени персонажа")
L("SHOW_TERRAIN_WARNING", "Показывать предупреждения")
L("SHOW_TERRAIN_WARNING_TOOLTIP", "Показывать предупреждения о повреждении рельефа")
L("SHOW_THEATRE_WARNING", "Show warnings in the Theatre of War")
L("SLASH_MISSING", "missing")
L("STACKS", "Количество стаков") -- Stack count
L("THEATRE_FAIL", "побеждён") -- bested
L("THEATRE_SUCCESS", "побеждён") -- defeated
L("TOMESHELL", "Книжная оболочка") -- Tomeshell
L("TOMESHELL_COUNT", "<<1[Осталось 0/Осталось $d]>>") -- <<1[0 remaining/1 remaining/$d remaining]>>
L("USE_AUTO_AVOID", "Автоматически помечать бесполезные бафы") -- Use automatic avoids
L(
    "USE_AUTO_AVOID_TOOLTIP",
    "Автоматически помечать строфы и видения как бесполезные, если у вас не выбраны на панели нужные для них навыки."
) -- Automatically mark verses or visions that are of no use to you due to unslotted skills
L("WARNING", "Прим.: выпадающие списки могут не обновляться до перезагрузки UI.") -- Warning: Dropdowns may not refresh without a UI reload
L("WEREWOLF_BEHEMOTH", "Чудовищный вервольф") -- Werewolf Behemoth

-- Keybinds
L("SI_BINDING_NAME_ARCHIVEHELPER_MARK_CURRENT_TARGET", "Поставить метку на цель") -- Mark Current Target
L("SI_BINDING_NAME_ARCHIVEHELPER_UNMARK_CURRENT_TARGET", "Убрать метку с цели") -- Unmark Current Target
L("SI_BINDING_NAME_ARCHIVEHELPER_TOGGLE_CROSSING_HELPER", "Помощник Коварного Перекрестка") -- Toggle Crossing Helper
-- luacheck: pop
