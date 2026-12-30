// Exam-hub strings added with the mock-paper scoring, typed / handwritten
// answers and the per-level notebook. Kept apart from UIStrings.swift only
// because that file is already long; access is the same `L.key[language]`.

import Foundation

extension L {
    // Mock paper result
    public static let examGuideLine = L10nText(
        ko: "목표선(참고)", ja: "目安", zh: "参考线", en: "Suggested target")
    public static let examElapsed = L10nText(ko: "소요 시간", ja: "所要時間", zh: "用时", en: "Time taken")
    public static let examBySection = L10nText(
        ko: "유형별 결과", ja: "大問別の結果", zh: "各题型结果", en: "By section")
    public static let examFirstTry = L10nText(
        ko: "첫 시도 정답률", ja: "一発正解率", zh: "首次正确率", en: "First-try accuracy")
    public static let examPracticeDone = L10nText(
        ko: "연습 완료!", ja: "練習完了！", zh: "练习完成！", en: "Practice complete!")
    public static let points = L10nText(ko: "점", ja: "点", zh: "分", en: " pts")
    public static let minutesUnit = L10nText(ko: "분", ja: "分", zh: "分钟", en: " min")
    public static let loadingQuestions = L10nText(
        ko: "문제를 불러오는 중…", ja: "問題を読み込み中…", zh: "正在加载题目…", en: "Loading questions…")

    // Answer modes
    public static let answerMode = L10nText(ko: "답하는 방법", ja: "解答方法", zh: "作答方式", en: "Answer by")
    public static let answerModeChoice = L10nText(ko: "보기 선택", ja: "選択肢", zh: "选择", en: "Choices")
    public static let answerModeType = L10nText(
        ko: "입력", ja: "入力", zh: "输入", en: "Type")
    public static let answerModeWrite = L10nText(
        ko: "손글씨", ja: "手書き", zh: "手写", en: "Write")
    public static let typeReadingPlaceholder = L10nText(
        ko: "히라가나로 읽기를 입력", ja: "読みをひらがなで入力", zh: "用平假名输入读音", en: "Type the reading in hiragana")
    public static let checkAnswer = L10nText(ko: "채점하기", ja: "答え合わせ", zh: "核对答案", en: "Check")
    public static let revealAnswer = L10nText(ko: "정답 확인", ja: "答えを見る", zh: "看答案", en: "Show answer")
    public static let selfMarkPrompt = L10nText(
        ko: "정답과 같게 썼나요?", ja: "正しく書けましたか？", zh: "写对了吗？", en: "Did you write it correctly?")
    public static let selfMarkRight = L10nText(ko: "맞았어요", ja: "書けた", zh: "写对了", en: "Got it")
    public static let selfMarkWrong = L10nText(ko: "틀렸어요", ja: "書けなかった", zh: "没写对", en: "Missed it")
    public static let clearCanvas = L10nText(ko: "지우기", ja: "消す", zh: "清除", en: "Clear")
    public static let correctAnswer = L10nText(ko: "정답", ja: "正解", zh: "正确答案", en: "Answer")
    public static let gradeTitle = L10nText(ko: "채점", ja: "採点", zh: "评分", en: "Grade")
    // 실전 모의고사 채점 시점 선택
    public static let gradeMode = L10nText(ko: "채점", ja: "採点", zh: "评分", en: "Grading")
    public static let gradeModeInstant = L10nText(
        ko: "한 문제씩 바로 확인", ja: "1問ずつ答え合わせ", zh: "每题立即看答案", en: "Check each answer")
    public static let gradeModeInstantSub = L10nText(
        ko: "답할 때마다 정답과 해설을 봐요. 시간제한 없음", ja: "答えるたびに正解と解説を表示。時間制限なし",
        zh: "每答一题就显示答案和解析，不限时", en: "See the answer and why after each question. No time limit")
    public static let gradeModeEnd = L10nText(
        ko: "다 풀고 한 번에 채점", ja: "最後にまとめて採点", zh: "做完后统一评分", en: "Mark at the end")
    public static let gradeModeEndSub = L10nText(
        ko: "실제 시험처럼 시간을 재고 끝까지 풀어요", ja: "本番のように時間を計って最後まで解く",
        zh: "像真实考试一样计时做完", en: "Timed, straight through, like the real exam")
    // Real-format paper (실전 모의고사)
    public static let realExam = L10nText(
        ko: "실전 모의고사", ja: "本番形式の模擬試験", zh: "实战模拟考试", en: "Full practice exam")
    public static func realExamSub(_ exam: ExamType, _ language: AppLanguage) -> String {
        exam == .kanken ? kankenRealExamSub[language] : jlptRealExamSub[language]
    }
    private static let jlptRealExamSub = L10nText(
        ko: "문자·어휘를 실제 시험과 같은 구성으로", ja: "文字・語彙を本番と同じ構成で",
        zh: "文字词汇部分，题型题数同正式考试",
        en: "The vocabulary part, laid out like the real test")
    private static let kankenRealExamSub = L10nText(
        ko: "실제 시험지와 같은 문제 구성·배점·시간",
        ja: "本番と同じ大問構成・配点・時間",
        zh: "与正式试卷相同的大题结构、配分和时间",
        en: "The real paper's sections, points and time limit")
    public static let realExamStart = L10nText(
        ko: "실전 모의고사 시작", ja: "本番形式で始める", zh: "开始实战模拟", en: "Start full exam")
    public static let realExamDone = L10nText(
        ko: "실전 모의고사 채점 결과", ja: "本番形式 模擬試験の結果", zh: "实战模拟考试成绩",
        en: "Full practice exam results")
    public static let realExamPassed = L10nText(
        ko: "합격 점수를 넘었어요!", ja: "合格点に達しました！", zh: "达到合格分数！",
        en: "You reached the pass mark!")
    // JLPT publishes no pass mark for 文字・語彙 alone, so its papers show a target.
    public static let jlptTargetReached = L10nText(
        ko: "목표 점수를 넘었어요!", ja: "目安の点数に達しました！", zh: "达到参考分数！",
        en: "You reached the suggested target!")
    /// N1 / N2 share their sitting with 文法・読解, so only there is the time a guide too.
    public static func jlptPaperNote(timeIsGuide: Bool, _ language: AppLanguage) -> String {
        jlptPointsNote[language] + (timeIsGuide ? jlptTimeNote[language] : "")
    }
    private static let jlptPointsNote = L10nText(
        ko: "1문제 1점으로 채점해요. JLPT는 문자·어휘만의 합격 점수를 공개하지 않아 목표선(60%)은 참고용이에요.",
        ja: "1問1点で採点します。JLPTは文字・語彙だけの合格点を公表していないため、目安（60%）は参考です。",
        zh: "每题1分。JLPT未公布文字・词汇部分的单独合格分，因此参考线（60%）仅供参考。",
        en: "One point per question. JLPT publishes no pass mark for vocabulary alone, so the 60% target is only a guide.")
    private static let jlptTimeNote = L10nText(
        ko: " 실제 시험은 문법·독해와 시간을 함께 쓰므로 시간도 권장 페이스예요.",
        ja: "本番は文法・読解と同じ試験時間なので、時間もペースの目安です。",
        zh: "正式考试与语法・阅读共用时间，因此这里的时间也是建议用时。",
        en: " The real test shares its time with grammar and reading, so the time is a suggested pace.")
    public static func belowTargetPoints(_ n: Int, _ language: AppLanguage) -> String {
        switch language {
        case .ko: "목표 점수까지 \(n)점 남았어요"
        case .ja: "目安の点数まであと\(n)点"
        case .zh: "距参考分数还差\(n)分"
        case .en: "\(n) points short of the suggested target"
        }
    }
    public static let paperTotal = L10nText(ko: "만점", ja: "満点", zh: "满分", en: "Total")
    public static let passMark = L10nText(ko: "합격 점수", ja: "合格点", zh: "合格分数", en: "Pass mark")

    public static func belowPassPoints(_ n: Int, _ language: AppLanguage) -> String {
        switch language {
        case .ko: "합격 점수까지 \(n)점 남았어요"
        case .ja: "合格点まであと\(n)点"
        case .zh: "距合格分数还差\(n)分"
        case .en: "\(n) points short of the pass mark"
        }
    }

    public static func reviewMissed(_ n: Int, _ language: AppLanguage) -> String {
        switch language {
        case .ko: "틀린 문제 다시 보기 (\(n))"
        case .ja: "間違えた問題を見直す（\(n)）"
        case .zh: "查看答错的题（\(n)）"
        case .en: "Review missed questions (\(n))"
        }
    }

    public static let yourAnswer = L10nText(ko: "내 답", ja: "あなたの答え", zh: "你的答案", en: "Your answer")

    // Hub
    public static let examLevelPicker = L10nText(
        ko: "시험 급수", ja: "受験する級", zh: "考试级别", en: "Exam level")

    // Generated-question labels (were hard-coded Japanese)
    public static let labelMeaning = L10nText(ko: "뜻", ja: "意味", zh: "意思", en: "Meaning")
    public static let labelOn = L10nText(ko: "음독", ja: "音読み", zh: "音读", en: "On'yomi")
    public static let labelKun = L10nText(ko: "훈독", ja: "訓読み", zh: "训读", en: "Kun'yomi")
    public static let labelYojiBlank = L10nText(
        ko: "□에 들어갈 한자", ja: "□に入る漢字", zh: "填入□的汉字", en: "Kanji for the □")
    public static let labelAntonym = L10nText(ko: "반의어", ja: "対義語", zh: "反义词", en: "Antonym")
    public static let labelSynonym = L10nText(ko: "유의어", ja: "類義語", zh: "近义词", en: "Synonym")
    public static let labelOkurigana = L10nText(
        ko: "알맞은 오쿠리가나", ja: "正しい送りがな", zh: "正确的送假名", en: "Correct okurigana")

    /// 筆順's answer is an ordinal ("3画目"), not a stroke count ("3画").
    public static func strokeOrdinal(_ n: Int, _ language: AppLanguage) -> String {
        switch language {
        case .ko: n == 1 ? "첫 번째 획" : "\(n)번째 획"
        case .ja: "\(n)画目"
        case .zh: "第\(n)笔"
        case .en: "Stroke \(n)"
        }
    }

    /// "12:05"-style elapsed time.
    public static func clock(_ seconds: Int) -> String {
        let s = max(0, seconds)
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

extension L {
    public static let timeLimit = L10nText(ko: "제한 시간", ja: "制限時間", zh: "限时", en: "Time limit")
    public static let timeLeft = L10nText(ko: "남은 시간", ja: "残り時間", zh: "剩余时间", en: "Time left")
    public static let timeUp = L10nText(
        ko: "시간 종료 — 풀지 못한 문제는 오답으로 처리했어요",
        ja: "時間切れ — 未解答の問題は不正解になりました",
        zh: "时间到 — 未作答的题按错误计算", en: "Time's up — unanswered questions count as wrong")
}
