-- Localized string dictionary for Shattered Realms: Campfire Astrolabe.
-- Zero DST global dependencies. All four locales share an identical key set.

local M = {}

local STRINGS = {
    ["zh-TW"] = {
        mod_title = "碎界星盤",
        mod_subtitle = "營火旁的元素連鎖棋盤",
        hud_toggle_label = "星盤",
        hud_toggle_tip = "開啟／關閉碎界星盤",

        tab_board = "碎界星盤",
        tab_codex = "元素圖鑑",
        tab_about = "關於碎界 & 導航",

        mode_puzzle = "解謎模式",
        mode_endless = "無盡波次",
        puzzle_label = "關卡 %d / %d",
        wave_label = "第 %d 波",
        moves_label = "步數 %d / %d",
        par_label = "目標 %d 步",
        score_label = "分數 %d",
        enemies_left = "剩餘敵影 %d",

        btn_reset = "重置",
        btn_undo = "復原",
        btn_prev_puzzle = "上一關",
        btn_next_puzzle = "下一關",
        btn_claim = "領取理智獎勵",
        btn_close = "關閉",
        btn_start_endless = "開始無盡",
        btn_select_dir = "方向：%s",

        dir_N = "上",
        dir_S = "下",
        dir_E = "右",
        dir_W = "左",

        rune_flame = "焰印",
        rune_frost = "霜印",
        rune_wall = "壁印",
        rune_vine = "蔓印",
        rune_rift = "裂隙",

        rune_flame_desc = "點燃藤蔓引發野火蔓延與蔓火引爆，擊中凍結目標觸發霜凝碎裂。",
        rune_frost_desc = "凍結敵影或鋪設冰面；與焰相撞會生成蒸氣迷霧。",
        rune_wall_desc = "在空格築起岩壁，可作為裂隙撞壁的支點。",
        rune_vine_desc = "在空格催生藤蔓，串接野火連鎖與爆裂範圍。",
        rune_rift_desc = "朝選定方向推移敵影一格，墜入裂淵即刻擊殺或撞壁暈眩。",

        reaction_wildfire_spread = "野火蔓延",
        reaction_wildfire_spread_desc = "火焰沿著相鄰藤蔓連鎖擴散。",
        reaction_vine_detonation = "蔓火引爆",
        reaction_vine_detonation_desc = "燃燒藤蔓爆裂並對周圍敵影造成傷害。",
        reaction_frost_shatter = "霜凝碎裂",
        reaction_frost_shatter_desc = "擊中凍結目標觸發高額碎裂傷害與暈眩。",
        reaction_steam_cloud = "蒸氣迷霧",
        reaction_steam_cloud_desc = "冰與火相遇產生迷霧，傷害並致盲鄰近敵影。",
        reaction_rift_chasm_kill = "裂隙墜淵",
        reaction_rift_chasm_kill_desc = "將敵影推入虛空裂淵，直接淘汰並獲高分。",
        reaction_rift_wall_slam = "裂隙撞壁",
        reaction_rift_wall_slam_desc = "將敵影推撞岩壁、邊界或其他敵影，造成傷害並暈眩。",

        reactions_heading = "最近觸發反應",
        reactions_none = "尚未觸發元素反應",
        codex_runes_heading = "五種元素符文",
        codex_reactions_heading = "六種元素反應",

        puzzle_1_title = "淵邊初推",
        puzzle_1_hint = "用裂隙將暗影向右推入深淵。",
        puzzle_2_title = "晶壁震盪",
        puzzle_2_hint = "將敵影推向右側岩壁以撞壁收尾。",
        puzzle_3_title = "野火連蔓",
        puzzle_3_hint = "點燃藤蔓橋，以連鎖爆裂擊敗兩影。",
        puzzle_4_title = "霜封碎擊",
        puzzle_4_hint = "先凍結目標，再以焰印引爆碎裂。",
        puzzle_5_title = "冰火交鳴",
        puzzle_5_hint = "在中央先鋪霜印再投焰印，以蒸氣迷霧擊破。",
        puzzle_6_title = "蔓橋合圍",
        puzzle_6_hint = "在中央築起藤蔓橋後點燃，一次波及兩側敵影。",

        enemy_shade = "裂影",
        enemy_frostling = "霜靈",
        enemy_briar_husk = "棘殼",
        enemy_ember_warden = "餘燼守衛",

        status_playing = "選擇符文並點擊棋格施放。",
        status_won = "星盤共鳴完成！靠近燃燒火源可領取理智獎勵。",
        status_lost = "符文或步數耗盡，請重置或復原後再試。",
        status_wave_cleared = "波次清空！請從三枚聖物中擇一強化。",
        status_invalid_move = "無法在此施放：%s",
        status_claim_sent = "已向伺服器提出理智獎勵驗證。",
        status_claim_granted = "營火共鳴完成，恢復 %d 點理智。",
        status_claim_need_fire = "請靠近燃燒中的火源再領取獎勵。",
        status_claim_cooldown = "理智獎勵冷卻中，請於 %d 秒後再試。",
        status_claim_disabled = "本伺服器已關閉星盤理智獎勵。",
        status_claim_invalid = "無法驗證獎勵請求。",
        status_claim_unsolved = "請先通關當前解謎或完成至少一波無盡挑戰。",

        relic_modal_title = "聖物抉擇（三選一）",
        relic_ember_lens = "餘燼透鏡",
        relic_ember_lens_desc = "焰印與蔓火傷害 +1。",
        relic_cryo_prism = "寒霜稜鏡",
        relic_cryo_prism_desc = "霜凝碎裂傷害 +1。",
        relic_mason_seal = "築石印記",
        relic_mason_seal_desc = "裂隙撞壁與碰撞傷害 +1。",
        relic_thorn_heart = "棘蔓之心",
        relic_thorn_heart_desc = "每波額外獲得 1 枚蔓印。",
        relic_rift_magnet = "裂隙磁核",
        relic_rift_magnet_desc = "每波額外獲得 1 枚裂隙。",
        relic_campfire_aura = "營火微光",
        relic_campfire_aura_desc = "每波額外 1 步且反應分數提升。",

        charm_flame_name = "焰印護符",
        charm_flame_desc = "蘊含餘燼暖意的隨身護符，微幅禦寒。",
        charm_flame_inspect = "掌心留著一簇不會燙傷的碎界火光。",
        charm_frost_name = "霜印護符",
        charm_frost_desc = "散發清涼霜氣的隨身護符，微幅降溫。",
        charm_frost_inspect = "寒霧在稜角間緩緩流動。",
        charm_wall_name = "壁印護符",
        charm_wall_desc = "堅韌如石的微護甲護符，帶來些許定心感。",
        charm_wall_inspect = "像碎界樹根畔的古老石紋一樣安穩。",
        charm_vine_name = "蔓印護符",
        charm_vine_desc = "輕柔共鳴草木氣息的護符，微幅舒緩理智。",
        charm_vine_inspect = "細小的藤紋隨著營火呼吸。",

        about_heading = "關於 Shattered Realms",
        about_body = "《營火旁的碎界星盤》將碎界戰棋的核心元素連鎖濃縮進 6x6 營火棋盤。於碎界樹的旅途中稍作歇息，試著在火光旁觸發六種元素反應吧！",
        about_rule = "防刷規則：需存活、靠近燃燒中的火源，並由伺服器驗證冷卻與上限後才會發放理智值。",
        about_version = "模組版本：%s",
        nav_demo = "網頁免登入試玩",
        nav_site = "碎界官網",
        nav_repo = "GitHub 原始碼",
        nav_opened = "已嘗試開啟連結：%s",
        nav_unavailable = "目前環境不支援自動開啟網址：%s",
    },

    ["zh-CN"] = {
        mod_title = "碎界星盘",
        mod_subtitle = "营火旁的元素连锁棋盘",
        hud_toggle_label = "星盘",
        hud_toggle_tip = "打开／关闭碎界星盘",

        tab_board = "碎界星盘",
        tab_codex = "元素图鉴",
        tab_about = "关于碎界 & 导航",

        mode_puzzle = "解谜模式",
        mode_endless = "无尽波次",
        puzzle_label = "关卡 %d / %d",
        wave_label = "第 %d 波",
        moves_label = "步数 %d / %d",
        par_label = "目标 %d 步",
        score_label = "分数 %d",
        enemies_left = "剩余敌影 %d",

        btn_reset = "重置",
        btn_undo = "撤回",
        btn_prev_puzzle = "上一关",
        btn_next_puzzle = "下一关",
        btn_claim = "领取理智奖励",
        btn_close = "关闭",
        btn_start_endless = "开始无尽",
        btn_select_dir = "方向：%s",

        dir_N = "上",
        dir_S = "下",
        dir_E = "右",
        dir_W = "左",

        rune_flame = "焰印",
        rune_frost = "霜印",
        rune_wall = "壁印",
        rune_vine = "蔓印",
        rune_rift = "裂隙",

        rune_flame_desc = "点燃藤蔓引发野火蔓延与蔓火引爆，击中冻结目标触发霜凝碎裂。",
        rune_frost_desc = "冻结敌影或铺设冰面；与焰相撞会生成蒸气迷雾。",
        rune_wall_desc = "在空格筑起岩壁，可作为裂隙撞壁的支点。",
        rune_vine_desc = "在空格催生藤蔓，串接野火连锁与爆裂范围。",
        rune_rift_desc = "朝选定方向推移敌影一格，坠入裂渊即刻击杀或撞壁晕眩。",

        reaction_wildfire_spread = "野火蔓延",
        reaction_wildfire_spread_desc = "火焰沿着相邻藤蔓连锁扩散。",
        reaction_vine_detonation = "蔓火引爆",
        reaction_vine_detonation_desc = "燃烧藤蔓爆裂并对周围敌影造成伤害。",
        reaction_frost_shatter = "霜凝碎裂",
        reaction_frost_shatter_desc = "击中冻结目标触发高额碎裂伤害与晕眩。",
        reaction_steam_cloud = "蒸气迷雾",
        reaction_steam_cloud_desc = "冰与火相遇产生迷雾，伤害并致盲邻近敌影。",
        reaction_rift_chasm_kill = "裂隙坠渊",
        reaction_rift_chasm_kill_desc = "将敌影推入虚空裂渊，直接淘汰并获高分。",
        reaction_rift_wall_slam = "裂隙撞壁",
        reaction_rift_wall_slam_desc = "将敌影推撞岩壁、边界或其他敌影，造成伤害并晕眩。",

        reactions_heading = "最近触发反应",
        reactions_none = "尚未触发元素反应",
        codex_runes_heading = "五种元素符文",
        codex_reactions_heading = "六种元素反应",

        puzzle_1_title = "渊边初推",
        puzzle_1_hint = "用裂隙将暗影向右推入深渊。",
        puzzle_2_title = "晶壁震荡",
        puzzle_2_hint = "将敌影推向右侧岩壁以撞壁收尾。",
        puzzle_3_title = "野火连蔓",
        puzzle_3_hint = "点燃藤蔓桥，以连锁爆裂击败两影。",
        puzzle_4_title = "霜封碎击",
        puzzle_4_hint = "先冻结目标，再以焰印引爆碎裂。",
        puzzle_5_title = "冰火交鸣",
        puzzle_5_hint = "在中央先铺霜印再投焰印，以蒸气迷雾击破。",
        puzzle_6_title = "蔓桥合围",
        puzzle_6_hint = "在中央筑起藤蔓桥后点燃，一次波及两侧敌影。",

        enemy_shade = "裂影",
        enemy_frostling = "霜灵",
        enemy_briar_husk = "棘壳",
        enemy_ember_warden = "余烬守卫",

        status_playing = "选择符文并点击棋格施放。",
        status_won = "星盘共鸣完成！靠近燃烧火源可领取理智奖励。",
        status_lost = "符文或步数耗尽，请重置或撤回后再试。",
        status_wave_cleared = "波次清空！请从三枚圣物中择一强化。",
        status_invalid_move = "无法在此施放：%s",
        status_claim_sent = "已向服务器提出理智奖励验证。",
        status_claim_granted = "营火共鸣完成，恢复 %d 点理智。",
        status_claim_need_fire = "请靠近燃烧中的火源再领取奖励。",
        status_claim_cooldown = "理智奖励冷却中，请于 %d 秒后再试。",
        status_claim_disabled = "本服务器已关闭星盘理智奖励。",
        status_claim_invalid = "无法验证奖励请求。",
        status_claim_unsolved = "请先通关当前解谜或完成至少一波无尽挑战。",

        relic_modal_title = "圣物抉择（三选一）",
        relic_ember_lens = "余烬透镜",
        relic_ember_lens_desc = "焰印与蔓火伤害 +1。",
        relic_cryo_prism = "寒霜棱镜",
        relic_cryo_prism_desc = "霜凝碎裂伤害 +1。",
        relic_mason_seal = "筑石印记",
        relic_mason_seal_desc = "裂隙撞壁与碰撞伤害 +1。",
        relic_thorn_heart = "棘蔓之心",
        relic_thorn_heart_desc = "每波额外获得 1 枚蔓印。",
        relic_rift_magnet = "裂隙磁核",
        relic_rift_magnet_desc = "每波额外获得 1 枚裂隙。",
        relic_campfire_aura = "营火微光",
        relic_campfire_aura_desc = "每波额外 1 步且反应分数提升。",

        charm_flame_name = "焰印护符",
        charm_flame_desc = "蕴含余烬暖意的随身护符，微幅御寒。",
        charm_flame_inspect = "掌心留着一簇不会烫伤的碎界火光。",
        charm_frost_name = "霜印护符",
        charm_frost_desc = "散发清凉霜气的随身护符，微幅降温。",
        charm_frost_inspect = "寒雾在棱角间缓缓流动。",
        charm_wall_name = "壁印护符",
        charm_wall_desc = "坚韧如石的微护甲护符，带来些许定心感。",
        charm_wall_inspect = "像碎界树根畔的古老石纹一样安稳。",
        charm_vine_name = "蔓印护符",
        charm_vine_desc = "轻柔共鸣草木气息的护符，微幅舒缓理智。",
        charm_vine_inspect = "细小的藤纹随着营火呼吸。",

        about_heading = "关于 Shattered Realms",
        about_body = "《营火旁的碎界星盘》将碎界战棋的核心元素连锁浓缩进 6x6 营火棋盘。在碎界树的旅途中稍作歇息，试着在火光旁触发六种元素反应吧！",
        about_rule = "防刷规则：需存活、靠近燃烧中的火源，并由服务器验证冷却与上限后才会发放理智值。",
        about_version = "模组版本：%s",
        nav_demo = "网页免登录试玩",
        nav_site = "碎界官网",
        nav_repo = "GitHub 源码",
        nav_opened = "已尝试打开链接：%s",
        nav_unavailable = "当前环境不支持自动打开网址：%s",
    },

    ["en"] = {
        mod_title = "Campfire Astrolabe",
        mod_subtitle = "Elemental Chain Board by the Fire",
        hud_toggle_label = "Astrolabe",
        hud_toggle_tip = "Toggle Shattered Realms: Campfire Astrolabe",

        tab_board = "Astrolabe",
        tab_codex = "Element Codex",
        tab_about = "About & Links",

        mode_puzzle = "Puzzle Mode",
        mode_endless = "Endless Waves",
        puzzle_label = "Puzzle %d / %d",
        wave_label = "Wave %d",
        moves_label = "Moves %d / %d",
        par_label = "Par %d",
        score_label = "Score %d",
        enemies_left = "Enemies %d",

        btn_reset = "Reset",
        btn_undo = "Undo",
        btn_prev_puzzle = "Prev",
        btn_next_puzzle = "Next",
        btn_claim = "Claim Sanity",
        btn_close = "Close",
        btn_start_endless = "Endless",
        btn_select_dir = "Dir: %s",

        dir_N = "Up",
        dir_S = "Down",
        dir_E = "Right",
        dir_W = "Left",

        rune_flame = "Flame",
        rune_frost = "Frost",
        rune_wall = "Wall",
        rune_vine = "Vine",
        rune_rift = "Rift",

        rune_flame_desc = "Ignites vines for wildfire spread and detonation, or shatters frozen foes.",
        rune_frost_desc = "Freezes foes or lays frost tiles; collides with flame to form steam.",
        rune_wall_desc = "Raises a stone barrier on an empty tile for Rift wall-slams.",
        rune_vine_desc = "Grows flammable vines on an empty tile to bridge wildfire chains.",
        rune_rift_desc = "Pushes an enemy one tile toward the chosen direction into chasms or walls.",

        reaction_wildfire_spread = "Wildfire Spread",
        reaction_wildfire_spread_desc = "Fire leaps across orthogonally adjacent vine tiles.",
        reaction_vine_detonation = "Vine Burn Detonation",
        reaction_vine_detonation_desc = "Burning vines erupt and damage nearby enemies.",
        reaction_frost_shatter = "Frost Freeze & Shatter",
        reaction_frost_shatter_desc = "Striking a frozen foe triggers heavy shatter damage and stun.",
        reaction_steam_cloud = "Steam Cloud",
        reaction_steam_cloud_desc = "Frost meets flame to scald and blind adjacent enemies.",
        reaction_rift_chasm_kill = "Rift Chasm Kill",
        reaction_rift_chasm_kill_desc = "Shoving an enemy into a void chasm eliminates it immediately.",
        reaction_rift_wall_slam = "Rift Wall Slam",
        reaction_rift_wall_slam_desc = "Slamming an enemy into walls, edges, or foes deals damage and stun.",

        reactions_heading = "Recent Reactions",
        reactions_none = "No elemental reactions yet",
        codex_runes_heading = "Five Elemental Runes",
        codex_reactions_heading = "Six Elemental Reactions",

        puzzle_1_title = "Edge of the Void",
        puzzle_1_hint = "Use Rift to shove the shade East into the chasm.",
        puzzle_2_title = "Crystal Impact",
        puzzle_2_hint = "Slam the warden into the eastern wall to finish it.",
        puzzle_3_title = "Wildfire Bridge",
        puzzle_3_hint = "Ignite the vine bridge to detonate both enemies.",
        puzzle_4_title = "Freeze and Break",
        puzzle_4_hint = "Freeze the target first, then shatter it with Flame.",
        puzzle_5_title = "Steam Chorus",
        puzzle_5_hint = "Lay Frost at center, then cast Flame for a Steam Cloud finish.",
        puzzle_6_title = "Bridged Ember",
        puzzle_6_hint = "Grow a vine in the center, then ignite it to blast both shades.",

        enemy_shade = "Shade",
        enemy_frostling = "Frostling",
        enemy_briar_husk = "Briar Husk",
        enemy_ember_warden = "Ember Warden",

        status_playing = "Select a rune and click a board cell to cast.",
        status_won = "Astrolabe cleared! Stand near a lit fire to claim Sanity.",
        status_lost = "Out of runes or moves. Reset or undo to try again.",
        status_wave_cleared = "Wave cleared! Choose one of three relics.",
        status_invalid_move = "Cannot cast here: %s",
        status_claim_sent = "Sanity reward verification sent to server.",
        status_claim_granted = "Campfire resonance granted %d Sanity.",
        status_claim_need_fire = "Stand near a lit fire before claiming Sanity.",
        status_claim_cooldown = "Sanity reward is on cooldown (%ds remaining).",
        status_claim_disabled = "Sanity rewards are disabled on this server.",
        status_claim_invalid = "Reward request could not be validated.",
        status_claim_unsolved = "Clear this puzzle or at least one endless wave first.",

        relic_modal_title = "Relic Draft (Pick 1 of 3)",
        relic_ember_lens = "Ember Lens",
        relic_ember_lens_desc = "+1 Flame and vine detonation damage.",
        relic_cryo_prism = "Cryo Prism",
        relic_cryo_prism_desc = "+1 Frost Shatter damage.",
        relic_mason_seal = "Mason Seal",
        relic_mason_seal_desc = "+1 Rift wall-slam and collision damage.",
        relic_thorn_heart = "Thorn Heart",
        relic_thorn_heart_desc = "+1 Vine charge each wave.",
        relic_rift_magnet = "Rift Magnet",
        relic_rift_magnet_desc = "+1 Rift charge each wave.",
        relic_campfire_aura = "Campfire Aura",
        relic_campfire_aura_desc = "+1 move each wave and bonus reaction score.",

        charm_flame_name = "Flame Charm",
        charm_flame_desc = "A pocket ember charm providing gentle warmth.",
        charm_flame_inspect = "It holds a tiny hearth spark from Shattered Realms.",
        charm_frost_name = "Frost Charm",
        charm_frost_desc = "A chilled charm providing gentle cooling.",
        charm_frost_inspect = "Soft frost curls silently across its facets.",
        charm_wall_name = "Wall Charm",
        charm_wall_desc = "A sturdy stone charm offering light protection and calm.",
        charm_wall_inspect = "Carved like ancient stone near the Shattered Realms Tree.",
        charm_vine_name = "Vine Charm",
        charm_vine_desc = "A living knot charm that gently steadies Sanity.",
        charm_vine_inspect = "Small woven tendrils pulse beside the campfire.",

        about_heading = "About Shattered Realms",
        about_body = "Campfire Astrolabe distills Shattered Realms elemental chains into a cozy 6x6 board beside your campfire. Rest beneath the Shattered Realms Tree in spirit and chain all six reactions!",
        about_rule = "Anti-exploit rule: Server verifies player is alive near a lit fire, respects cooldown, and caps Sanity restored.",
        about_version = "Mod Version: %s",
        nav_demo = "Play Web Demo",
        nav_site = "Official Site",
        nav_repo = "GitHub Source",
        nav_opened = "Attempted to open URL: %s",
        nav_unavailable = "URL opening is unavailable in this environment: %s",
    },

    ["ja"] = {
        mod_title = "砕界の星盤",
        mod_subtitle = "焚き火のそばの元素連鎖盤",
        hud_toggle_label = "星盤",
        hud_toggle_tip = "砕界の星盤を開く／閉じる",

        tab_board = "砕界星盤",
        tab_codex = "元素図鑑",
        tab_about = "作品案内 & リンク",

        mode_puzzle = "パズル",
        mode_endless = "無限ウェーブ",
        puzzle_label = "ステージ %d / %d",
        wave_label = "ウェーブ %d",
        moves_label = "手数 %d / %d",
        par_label = "目標 %d 手",
        score_label = "スコア %d",
        enemies_left = "残り敵影 %d",

        btn_reset = "リセット",
        btn_undo = "戻す",
        btn_prev_puzzle = "前へ",
        btn_next_puzzle = "次へ",
        btn_claim = "正気度を受け取る",
        btn_close = "閉じる",
        btn_start_endless = "無限開始",
        btn_select_dir = "方向：%s",

        dir_N = "上",
        dir_S = "下",
        dir_E = "右",
        dir_W = "左",

        rune_flame = "炎印",
        rune_frost = "霜印",
        rune_wall = "壁印",
        rune_vine = "蔓印",
        rune_rift = "裂隙",

        rune_flame_desc = "蔓に点火して野火延焼・蔓火爆破を起こし、凍結中の敵を砕く。",
        rune_frost_desc = "敵を凍結または氷床を生成し、炎と交わると蒸気霧を生む。",
        rune_wall_desc = "空きマスに岩壁を築き、裂隙の壁叩きつけに使う。",
        rune_vine_desc = "空きマスに蔓を伸ばし、野火連鎖の橋を架ける。",
        rune_rift_desc = "指定方向へ敵を1マス押し、深淵落下や壁激突を起こす。",

        reaction_wildfire_spread = "野火延焼",
        reaction_wildfire_spread_desc = "炎が隣接する蔓へ連鎖的に広がる。",
        reaction_vine_detonation = "蔓火爆破",
        reaction_vine_detonation_desc = "燃えた蔓が爆裂し、周囲の敵にダメージを与える。",
        reaction_frost_shatter = "霜凝粉砕",
        reaction_frost_shatter_desc = "凍結した敵への一撃で大ダメージと怯みを与える。",
        reaction_steam_cloud = "蒸気霧",
        reaction_steam_cloud_desc = "氷と炎の衝突で蒸気が立ち、隣接する敵を傷つけ盲目にする。",
        reaction_rift_chasm_kill = "裂隙墜淵",
        reaction_rift_chasm_kill_desc = "敵を虚空の穴へ突き落として即座に撃破する。",
        reaction_rift_wall_slam = "裂隙激突",
        reaction_rift_wall_slam_desc = "岩壁・盤端・他の敵へぶつけてダメージと怯みを与える。",

        reactions_heading = "直近の反応",
        reactions_none = "まだ元素反応は起きていません",
        codex_runes_heading = "五つの元素ルーン",
        codex_reactions_heading = "六つの元素反応",

        puzzle_1_title = "深淵への一押し",
        puzzle_1_hint = "裂隙で敵影を右の穴へ押し落とそう。",
        puzzle_2_title = "晶壁の衝撃",
        puzzle_2_hint = "敵を右の岩壁へ叩きつけて仕留めよう。",
        puzzle_3_title = "野火の架け橋",
        puzzle_3_hint = "蔓の橋に点火し、連鎖爆破で二体を倒そう。",
        puzzle_4_title = "凍結粉砕",
        puzzle_4_hint = "先に霜印で凍らせ、次に炎印で砕こう。",
        puzzle_5_title = "氷炎の蒸気",
        puzzle_5_hint = "中央に霜印、続けて炎印で蒸気霧を起こそう。",
        puzzle_6_title = "蔓橋の挟撃",
        puzzle_6_hint = "中央に蔓を伸ばして点火し、左右の敵を同時に倒そう。",

        enemy_shade = "裂影",
        enemy_frostling = "霜霊",
        enemy_briar_husk = "棘殻",
        enemy_ember_warden = "残火の番人",

        status_playing = "ルーンを選び、盤面のマスをクリックしてください。",
        status_won = "星盤クリア！燃える火源のそばで正気度を受け取れます。",
        status_lost = "ルーンか手数が尽きました。リセットまたは戻して再挑戦。",
        status_wave_cleared = "ウェーブ突破！三つの遺物から一つ選んでください。",
        status_invalid_move = "ここでは発動できません：%s",
        status_claim_sent = "サーバーへ正気度報酬の確認を送信しました。",
        status_claim_granted = "焚き火と共鳴し、正気度が %d 回復しました。",
        status_claim_need_fire = "燃えている火源のそばで受け取ってください。",
        status_claim_cooldown = "報酬はクールダウン中です（残り %d 秒）。",
        status_claim_disabled = "このサーバーでは正気度報酬は無効です。",
        status_claim_invalid = "報酬リクエストを確認できませんでした。",
        status_claim_unsolved = "先にパズルをクリアするか無限ウェーブを1波突破してください。",

        relic_modal_title = "遺物選択（三択）",
        relic_ember_lens = "残火のレンズ",
        relic_ember_lens_desc = "炎印と蔓火のダメージ +1。",
        relic_cryo_prism = "寒霜プリズム",
        relic_cryo_prism_desc = "霜凝粉砕ダメージ +1。",
        relic_mason_seal = "築石の印",
        relic_mason_seal_desc = "裂隙激突ダメージ +1。",
        relic_thorn_heart = "棘蔓の核",
        relic_thorn_heart_desc = "各ウェーブの蔓印 +1。",
        relic_rift_magnet = "裂隙磁核",
        relic_rift_magnet_desc = "各ウェーブの裂隙 +1。",
        relic_campfire_aura = "焚き火の加護",
        relic_campfire_aura_desc = "各ウェーブの手数 +1 と反応スコア増加。",

        charm_flame_name = "炎印のお守り",
        charm_flame_desc = "穏やかなぬくもりを宿す携帯護符。",
        charm_flame_inspect = "手のひらに小さな残り火の光を宿している。",
        charm_frost_name = "霜印のお守り",
        charm_frost_desc = "ほのかな涼気を放つ携帯護符。",
        charm_frost_inspect = "静かな霜の霧が角に沿って漂っている。",
        charm_wall_name = "壁印のお守り",
        charm_wall_desc = "わずかな護りと落ち着きを与える石のお守り。",
        charm_wall_inspect = "碎界樹の根元の古い石紋のように揺るがない。",
        charm_vine_name = "蔓印のお守り",
        charm_vine_desc = "正気度を穏やかに支える草木の護符。",
        charm_vine_inspect = "細い蔓の紋様が焚き火と共に息づいている。",

        about_heading = "Shattered Realms について",
        about_body = "『焚き火のそばの砕界星盤』は、元素連鎖の面白さを 6x6 の盤面に凝縮したミニゲームです。碎界樹を巡る旅の合間に、焚き火のそばで六つの反応を試してみましょう。",
        about_rule = "不正防止：生存中かつ燃える火源のそばにいる場合のみ、サーバー検証とクールダウンを経て正気度を付与します。",
        about_version = "バージョン：%s",
        nav_demo = "ブラウザ体験版",
        nav_site = "公式サイト",
        nav_repo = "GitHub ソース",
        nav_opened = "URL を開きます：%s",
        nav_unavailable = "この環境では URL を開けません：%s",
    },
}

M.SUPPORTED_LOCALES = { "zh-TW", "zh-CN", "en", "ja" }

function M.GetAll()
    return STRINGS
end

function M.GetLocale(configured_lang, dst_lang_code)
    if type(configured_lang) == "string" and configured_lang ~= "auto" and STRINGS[configured_lang] ~= nil then
        return configured_lang
    end

    if type(dst_lang_code) == "string" then
        local lower = string.lower(dst_lang_code)
        if string.find(lower, "schinese", 1, true)
            or string.find(lower, "zh%-cn")
            or string.find(lower, "zh_cn", 1, true)
            or string.find(lower, "zh%-sg")
            or string.find(lower, "zh_sg", 1, true)
            or string.find(lower, "zh%-hans")
        then
            return "zh-CN"
        end
        if string.find(lower, "tchinese", 1, true) or string.find(lower, "zh%-tw") or string.find(lower, "zh_tw", 1, true) or string.find(lower, "zh%-hk") or string.find(lower, "zh%-hant") or string.sub(lower, 1, 2) == "zh" then
            return "zh-TW"
        end
        if string.find(lower, "japanese", 1, true) or string.sub(lower, 1, 2) == "ja" then
            return "ja"
        end
    end

    return "en"
end

function M.T(locale, key, ...)
    local dict = STRINGS[locale] or STRINGS["en"]
    local template = dict[key]
    if template == nil then
        template = STRINGS["en"][key]
    end
    if template == nil then
        return tostring(key)
    end
    local n = select("#", ...)
    if n == 0 then
        return template
    end
    local ok, formatted = pcall(string.format, template, ...)
    if ok and type(formatted) == "string" then
        return formatted
    end
    return template
end

return M
