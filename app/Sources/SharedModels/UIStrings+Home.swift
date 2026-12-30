// Home / first-run strings.

extension L {
    public static let reviewQuiz = L10nText(ko: "오늘의 복습", ja: "今日の復習", zh: "今日复习", en: "Today's review")

    // Onboarding
    public static let onboardingWelcome = L10nText(
        ko: "마이칸지에 오신 걸 환영해요", ja: "マイカンジへようこそ", zh: "欢迎使用 MyKanji", en: "Welcome to MyKanji")
    public static let onboardingIntro = L10nText(
        ko: "몇 가지만 정하면 오늘 공부할 한자를 준비해 둘게요.",
        ja: "いくつか選ぶだけで、今日の漢字を用意します。",
        zh: "只需选几项，就为你准备好今天要学的汉字。",
        en: "Pick a few things and today's kanji will be ready.")
    public static let onboardingLanguage = L10nText(
        ko: "설명 언어", ja: "説明の言語", zh: "解释语言", en: "Explanation language")
    public static let onboardingExam = L10nText(
        ko: "준비하는 시험", ja: "目指す試験", zh: "备考的考试", en: "Exam you're preparing for")
    public static let onboardingLevel = L10nText(
        ko: "시작할 급수", ja: "始める級・レベル", zh: "起始级别", en: "Starting level")
    public static let onboardingPerDay = L10nText(
        ko: "하루에 새로 배울 한자", ja: "1日に新しく覚える漢字", zh: "每天新学汉字", en: "New kanji per day")
    public static let onboardingStart = L10nText(ko: "시작하기", ja: "はじめる", zh: "开始", en: "Get started")
    public static let onboardingLater = L10nText(
        ko: "설정에서 언제든 바꿀 수 있어요", ja: "設定からいつでも変更できます",
        zh: "随时可在设置中更改", en: "You can change these any time in Settings")
    public static let examJLPTDesc = L10nText(
        ko: "일본어능력시험 N5~N1", ja: "日本語能力試験 N5〜N1", zh: "日语能力考试 N5～N1", en: "Japanese-Language Proficiency Test, N5–N1")
    public static let examKankenDesc = L10nText(
        ko: "일본 한자능력검정 10급~1급", ja: "日本漢字能力検定 10級〜1級", zh: "日本汉字能力检定 10级～1级",
        en: "Japan Kanji Aptitude Test, Levels 10–1")
    public static let doneTodayPullAhead = L10nText(
        ko: "미리 공부 완료! 수고했어요", ja: "先取り学習、おつかれさま！", zh: "提前学习完成，辛苦了！",
        en: "Studied ahead — nice work!")
}

extension L {
    public static let back = L10nText(ko: "뒤로", ja: "戻る", zh: "返回", en: "Back")
    public static let speak = L10nText(ko: "소리 듣기", ja: "読み上げ", zh: "朗读", en: "Listen")
    public static let clearSearch = L10nText(ko: "검색어 지우기", ja: "検索語を消す", zh: "清除搜索", en: "Clear search")
}

extension L {
    public static let similarKanji = L10nText(
        ko: "모양이 비슷한 한자", ja: "形の似た漢字", zh: "形近字", en: "Look-alike kanji")
}

extension L {
}

// Counted phrases. English needs a plural; the CJK languages just attach a
// counter, so each is a function rather than "\(n)" + a unit string.
extension L {

    public static func questionCount(_ n: Int, _ language: AppLanguage) -> String {
        switch language {
        case .ko: "\(n)문항"
        case .ja: "\(n)問"
        case .zh: "\(n)题"
        case .en: n == 1 ? "1 question" : "\(n) questions"
        }
    }

    public static func strokeCount(_ n: Int, _ language: AppLanguage) -> String {
        switch language {
        case .ko: "\(n)획"
        case .ja, .zh: "\(n)画"
        case .en: n == 1 ? "1 stroke" : "\(n) strokes"
        }
    }

    /// Where the plan starts in the level — an ordinal, not a count.
    public static func startFrom(_ n: Int, _ language: AppLanguage) -> String {
        switch language {
        case .ko: "\(n)번째부터"
        case .ja: "\(n)字目から"
        case .zh: "从第\(n)字开始"
        case .en: "From #\(n)"
        }
    }

}

// Home and the speed quiz.
extension L {
    public static let todaysKanji = L10nText(ko: "오늘의 한자", ja: "今日の漢字", zh: "今日汉字", en: "Today's kanji")
    public static let nextKanji = L10nText(ko: "다음 한자", ja: "次の漢字", zh: "接下来的汉字", en: "Up next")
    public static let studyMore = L10nText(ko: "더 공부하기", ja: "もっと学ぶ", zh: "继续学习", en: "Study more")
    public static let homePractice = L10nText(ko: "실력 키우기", ja: "力をつける", zh: "提升实力", en: "Practice")
    public static let homeLookUp = L10nText(ko: "찾아보기", ja: "調べる", zh: "查一查", en: "Look it up")
    public static let bySection = L10nText(ko: "유형별 연습", ja: "形式別練習", zh: "题型练习", en: "By section")
    public static let mockExams = L10nText(ko: "모의고사", ja: "模擬試験", zh: "模拟考试", en: "Mock exam")
    public static let writeKanji = L10nText(ko: "손으로 쓰기", ja: "手書き練習", zh: "手写练习", en: "Writing")
    public static let reviewShort = L10nText(ko: "복습", ja: "復習", zh: "复习", en: "Review")
    public static let shortKanji = L10nText(ko: "한자", ja: "漢字", zh: "汉字", en: "Kanji")
    public static let shortWords = L10nText(ko: "단어", ja: "単語", zh: "单词", en: "Words")
    public static let shortIdioms = L10nText(ko: "사자성어", ja: "四字熟語", zh: "四字熟语", en: "Idioms")
    public static let searchEverything = L10nText(
        ko: "한자·단어·뜻 검색", ja: "漢字・単語・意味で検索", zh: "搜索汉字·单词·释义", en: "Search kanji, words, meanings")

    public static let speedQuiz = L10nText(ko: "60초 스피드 퀴즈", ja: "60秒スピードクイズ", zh: "60秒快速问答", en: "60-second speed quiz")
    public static let speedRules = L10nText(
        ko: "단어의 읽는 법을 골라요.\n연속으로 맞히면 점수가 커지고, 틀리면 3초가 줄어요.",
        ja: "単語の読み方を選びます。\n続けて正解すると得点アップ、間違えると3秒減ります。",
        zh: "选出单词的读音。\n连续答对得分更高，答错减3秒。",
        en: "Pick the reading of each word.\nStreaks score more; a miss costs 3 seconds.")
    // Widget and Apple Watch.
    public static let nextCard = L10nText(ko: "다음 카드", ja: "次のカード", zh: "下一张", en: "Next card")
    public static let watchCards = L10nText(ko: "한자 카드", ja: "漢字カード", zh: "汉字卡片", en: "Kanji cards")
    public static let watchQuiz = L10nText(ko: "읽기 퀴즈", ja: "読みクイズ", zh: "读音测验", en: "Reading quiz")
    public static let watchSync = L10nText(
        ko: "iPhone에서 마이칸지를 한 번 열면 내 급수에 맞춰져요",
        ja: "iPhoneでマイカンジを一度開くと、自分の級に合わせて表示されます",
        zh: "在iPhone上打开一次我的汉字，即可同步你的级别",
        en: "Open MyKanji on your iPhone once to get your level")

    public static let speedStart = L10nText(ko: "시작!", ja: "スタート！", zh: "开始！", en: "Go!")
    public static let speedAgain = L10nText(ko: "한 번 더", ja: "もう一回", zh: "再来一次", en: "Play again")
    public static let speedNewBest = L10nText(ko: "최고 기록!", ja: "自己ベスト！", zh: "新纪录！", en: "New best!")
    public static let speedTimeUp = L10nText(ko: "시간 종료!", ja: "タイムアップ！", zh: "时间到！", en: "Time's up!")
    public static let speedMissed = L10nText(ko: "틀린 단어", ja: "間違えた単語", zh: "答错的单词", en: "Words you missed")
    public static let speedUnavailable = L10nText(
        ko: "이 급수에는 아직 낼 문제가 부족해요", ja: "この級はまだ問題が足りません",
        zh: "这个级别的题目还不够", en: "Not enough words at this level yet")

    public static func speedBest(_ score: Int, _ language: AppLanguage) -> String {
        L10nText(ko: "최고 \(score)점", ja: "ベスト \(score)点", zh: "最高 \(score)分", en: "Best \(score)")[language]
    }
    public static func speedPoints(_ score: Int, _ language: AppLanguage) -> String {
        L10nText(ko: "\(score)점", ja: "\(score)点", zh: "\(score)分", en: "\(score) pts")[language]
    }
    public static func speedCombo(_ combo: Int, _ language: AppLanguage) -> String {
        L10nText(ko: "\(combo)연속!", ja: "\(combo)連続！", zh: "\(combo)连对！", en: "\(combo) in a row!")[language]
    }
    public static func speedSummary(correct: Int, bestCombo: Int, _ language: AppLanguage) -> String {
        L10nText(ko: "정답 \(correct)개 · 최대 \(bestCombo)연속", ja: "正解 \(correct)問・最大 \(bestCombo)連続",
                 zh: "答对 \(correct)题 · 最多 \(bestCombo)连对", en: "\(correct) correct · best run \(bestCombo)")[language]
    }
}

// Writing: stroke-order coaching and the ways into it.
extension L {
    public static let speedQuizShort = L10nText(ko: "60초 퀴즈", ja: "60秒クイズ", zh: "60秒问答", en: "60-second quiz")
    public static let coachTitle = L10nText(ko: "획순 연습", ja: "書き順練習", zh: "笔顺练习", en: "Stroke by stroke")
    public static let coachSub = L10nText(
        ko: "한 획씩 확인하며 세 번 써요", ja: "一画ずつ確かめながら3回書く",
        zh: "逐笔检查，写三遍", en: "Three times each, every stroke checked")
    public static let sentenceWriting = L10nText(ko: "문장 속 쓰기", ja: "文の中で書く", zh: "句中书写", en: "In a sentence")
    public static let coachStart = L10nText(ko: "연습 시작", ja: "練習をはじめる", zh: "开始练习", en: "Start practising")
    public static let coachTrace = L10nText(ko: "따라 쓰기", ja: "なぞる", zh: "描写", en: "Trace")
    public static let coachDots = L10nText(ko: "시작점 보고", ja: "始点を見て", zh: "看起点写", en: "Start dots")
    public static let coachMemory = L10nText(ko: "안 보고 쓰기", ja: "見ないで書く", zh: "默写", en: "From memory")
    public static let coachBackwards = L10nText(
        ko: "방향이 반대예요. 반대쪽 끝에서 시작해요", ja: "向きが逆です。反対の端から書きましょう",
        zh: "方向反了，从另一端起笔", en: "Other way round: start from the far end")
    public static let coachTooEarly = L10nText(
        ko: "그 획은 나중이에요. 먼저 쓸 획이 있어요", ja: "その画はあとです。先に書く画があります",
        zh: "那一笔在后面，先写别的笔画", en: "That stroke comes later. Another one goes first")
    public static let coachWrong = L10nText(
        ko: "조금 달라요. 위치와 모양을 떠올려 보세요", ja: "少し違います。位置と形を思い出して",
        zh: "不太对，想想位置和形状", en: "Not quite. Think of where it sits and its shape")
    public static let coachFollow = L10nText(
        ko: "분홍색 획을 따라 써 보세요", ja: "ピンクの線をなぞってみよう",
        zh: "沿着粉色笔画写", en: "Follow the pink stroke")
    public static let coachStepDone = L10nText(ko: "좋아요! 이제 도움을 줄일게요", ja: "いいね！次はヒントを減らします", zh: "很好！接下来减少提示", en: "Nice! Now with less help")
    public static let coachKanjiDone = L10nText(ko: "안 보고 다 썼어요!", ja: "見ないで書けました！", zh: "默写完成！", en: "Written from memory!")
    public static let coachComesBack = L10nText(
        ko: "다 썼어요. 마지막에 한 번 더 나와요", ja: "書けました。最後にもう一度出ます",
        zh: "写完了，最后会再出现一次", en: "Done. It comes back once at the end")
    public static let coachSkip = L10nText(ko: "건너뛰기", ja: "スキップ", zh: "跳过", en: "Skip")
    public static let coachDone = L10nText(ko: "획순 연습 끝!", ja: "書き順練習おわり！", zh: "笔顺练习完成！", en: "Round finished!")
    public static let coachHelped = L10nText(ko: "도움이 필요했던 한자", ja: "ヒントを使った漢字", zh: "用过提示的汉字", en: "Kanji that needed a hint")
    public static let coachAgain = L10nText(ko: "이 한자만 다시", ja: "この漢字だけもう一度", zh: "只练这些", en: "Practise these again")

    public static func coachStroke(_ number: Int, of total: Int, _ language: AppLanguage) -> String {
        switch language {
        case .ko: "\(total)획 중 \(number)번째 획"
        case .ja: "\(total)画中 \(number)画目"
        case .zh: "共\(total)画，第\(number)画"
        case .en: "Stroke \(number) of \(total)"
        }
    }

    public static func coachClean(_ clean: Int, of total: Int, _ language: AppLanguage) -> String {
        switch language {
        case .ko: "\(total)자 중 \(clean)자를 도움 없이 썼어요"
        case .ja: "\(total)字のうち\(clean)字をヒントなしで書けました"
        case .zh: "\(total)个字中有\(clean)个没用提示"
        case .en: "\(clean) of \(total) written without a hint"
        }
    }
}

// Study reminders.
extension L {
    public static let studyReminders = L10nText(ko: "학습 알림", ja: "学習の通知", zh: "学习提醒", en: "Study reminders")
    public static let studyRemindersSub = L10nText(
        ko: "배우는 한자를 알림으로 만나요", ja: "いま学んでいる漢字が通知で届きます",
        zh: "通过通知复习正在学的汉字", en: "Meet the kanji you are learning in your notifications")
    public static let reminderTimes = L10nText(
        ko: "받을 시각 (하루 4번까지)", ja: "届く時刻（1日4回まで）", zh: "提醒时间（每天最多4次）", en: "When (up to 4 a day)")
    public static let reminderQuizTip = L10nText(
        ko: "퀴즈 알림은 길게 누르면 앱을 열지 않고 바로 답할 수 있어요. 틀린 문제는 30분 뒤에 한 번 더 나와요.",
        ja: "クイズの通知は長押しすると、アプリを開かずに答えられます。間違えた問題は30分後にもう一度届きます。",
        zh: "长按测验通知，无需打开应用即可作答。答错的题30分钟后会再出现一次。",
        en: "Touch and hold a quiz to answer without opening the app. A missed one comes back once, 30 minutes later.")
    public static let reminderQuizTipMac = L10nText(
        ko: "퀴즈 알림의 옵션을 누르면 앱을 열지 않고 바로 답할 수 있어요. 틀린 문제는 30분 뒤에 한 번 더 나와요.",
        ja: "クイズの通知の「オプション」から、アプリを開かずに答えられます。間違えた問題は30分後にもう一度届きます。",
        zh: "点按测验通知上的“选项”，无需打开应用即可作答。答错的题30分钟后会再出现一次。",
        en: "Use Options on a quiz notification to answer without opening the app. A missed one comes back once, 30 minutes later.")
    public static let openSystemSettings = L10nText(ko: "설정 앱 열기", ja: "設定アプリを開く", zh: "打开系统设置", en: "Open Settings")
    public static let reminderHowTo = L10nText(
        ko: "길게 눌러 답해 보세요", ja: "長押しして答えよう", zh: "长按作答", en: "Touch and hold to answer")
    public static let reminderHowToMac = L10nText(
        ko: "옵션을 눌러 답해 보세요", ja: "「オプション」から答えよう", zh: "点按“选项”作答", en: "Answer from Options")
    public static let reminderRetry = L10nText(
        ko: "아까 틀린 문제예요", ja: "さっき間違えた問題です", zh: "刚才答错的题", en: "You missed this one earlier")

    public static func reminderMeaning(_ kanji: String, _ language: AppLanguage) -> String {
        switch language {
        case .ko: "「\(kanji)」의 뜻은?"
        case .ja: "「\(kanji)」の意味は？"
        case .zh: "“\(kanji)”是什么意思？"
        case .en: "What does \(kanji) mean?"
        }
    }

    public static func reminderReading(_ word: String, _ language: AppLanguage) -> String {
        switch language {
        case .ko: "「\(word)」 어떻게 읽을까요?"
        case .ja: "「\(word)」の読み方は？"
        case .zh: "“\(word)”怎么读？"
        case .en: "How do you read \(word)?"
        }
    }
}
