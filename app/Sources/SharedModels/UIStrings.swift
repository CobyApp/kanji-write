// Central UI string table. Every interface label is pre-resolved to the selected
// AppLanguage and passed to `Text(_ String)` (which renders verbatim), so in-app
// language switching works reliably across all modules without String Catalogs
// or the process locale. Kanji/word CONTENT (glyphs, readings, glosses) is not
// here — only chrome.

/// A UI label in all four app languages.
public struct L10nText: Sendable, Equatable {
    public let ko: String
    public let ja: String
    public let zh: String
    public let en: String

    public init(ko: String, ja: String, zh: String, en: String) {
        self.ko = ko
        self.ja = ja
        self.zh = zh
        self.en = en
    }

    /// The label for the given app language.
    public subscript(_ language: AppLanguage) -> String {
        switch language {
        case .ko: ko
        case .ja: ja
        case .zh: zh
        case .en: en
        }
    }
}

/// All interface strings. Access as `L.study[appLanguage]`.
public enum L {
    // Navigation / sections
    public static let browse = L10nText(ko: "목록", ja: "一覧", zh: "列表", en: "Browse")
    public static let today = L10nText(ko: "오늘", ja: "今日", zh: "今天", en: "Today")
    public static let dictionary = L10nText(ko: "사전", ja: "辞書", zh: "词典", en: "Dictionary")
    public static let kanjiDictionary = L10nText(ko: "한자사전", ja: "漢字辞書", zh: "汉字词典", en: "Kanji dictionary")
    public static let wordDictionary = L10nText(ko: "단어사전", ja: "単語辞書", zh: "单词词典", en: "Word dictionary")
    public static let wordSearchPrompt = L10nText(
        ko: "단어·읽기·뜻으로 검색", ja: "単語・読み・意味で検索", zh: "按单词、读音、意思搜索",
        en: "Search words, readings, meanings")
    public static let noWordsFound = L10nText(
        ko: "단어를 찾을 수 없어요", ja: "単語が見つかりません", zh: "找不到单词", en: "No words found")
    public static let startStudy = L10nText(ko: "학습 시작", ja: "学習を始める", zh: "开始学习", en: "Start studying")
    // Level completion → advance to the next 급수. "{level}" is replaced at display.
    public static let startPractice = L10nText(ko: "한자 쓰기 테스트", ja: "書き取りテスト", zh: "书写测验", en: "Writing test")
    public static let close = L10nText(ko: "닫기", ja: "閉じる", zh: "关闭", en: "Close")
    public static let study = L10nText(ko: "학습", ja: "学習", zh: "学习", en: "Study")
    public static let review = L10nText(ko: "복습", ja: "復習", zh: "复习", en: "Review")
    public static let words = L10nText(ko: "단어", ja: "単語", zh: "单词", en: "Words")
    // Short tab label for the 표현(expression) side of the merged word dictionary.
    public static let wordbook = L10nText(ko: "단어장", ja: "単語帳", zh: "单词本", en: "Wordbook")
    public static let settings = L10nText(ko: "설정", ja: "設定", zh: "设置", en: "Settings")
    public static let kanji = L10nText(ko: "한자", ja: "漢字", zh: "汉字", en: "Kanji")
    /// The Mac's Help menu.
    public static let appWebsite = L10nText(
        ko: "마이칸지 소개 페이지", ja: "マイカンジのサイト", zh: "我的汉字网站", en: "MyKanji Website")
    public static let search = L10nText(ko: "검색", ja: "検索", zh: "搜索", en: "Search")
    public static let searchPrompt = L10nText(
        ko: "한자·읽기로 검색", ja: "漢字・読みで検索", zh: "按汉字、读音搜索", en: "Search kanji or reading")

    // Session
    public static let toLearn = L10nText(ko: "오늘 배울 한자", ja: "今日学ぶ漢字", zh: "今天要学的汉字", en: "To learn")
    public static let learn = L10nText(ko: "배우기", ja: "学ぶ", zh: "去学习", en: "Learn")
    public static let learned = L10nText(ko: "습득", ja: "習得", zh: "已掌握", en: "Learned")
    public static let doneToday = L10nText(
        ko: "오늘 학습 완료!", ja: "今日の学習は完了！", zh: "今日学习完成！", en: "All done for today!")
    public static let seeTomorrow = L10nText(ko: "내일 또 만나요", ja: "また明日ね", zh: "明天见", en: "See you tomorrow")

    // Home dashboard + study hub

    // Grades (FSRS)
    public static let gradeGood = L10nText(ko: "맞음", ja: "できた", zh: "记住了", en: "Good")

    // Detail sections
    public static let readings = L10nText(ko: "읽기", ja: "読み", zh: "读音", en: "Readings")
    public static let onReading = L10nText(ko: "음", ja: "音", zh: "音读", en: "On")
    public static let kunReading = L10nText(ko: "훈", ja: "訓", zh: "训读", en: "Kun")
    public static let strokeOrder = L10nText(ko: "획순", ja: "筆順", zh: "笔顺", en: "Stroke order")
    public static let radical = L10nText(ko: "부수", ja: "部首", zh: "部首", en: "Radical")
    public static let examples = L10nText(ko: "예문", ja: "例文", zh: "例句", en: "Examples")
    public static let related = L10nText(ko: "관련", ja: "関連", zh: "相关", en: "Related")
    public static let antonym = L10nText(ko: "반의어", ja: "対義語", zh: "反义词", en: "Antonym")

    // Actions
    public static let addToReview = L10nText(ko: "복습에 추가", ja: "復習に追加", zh: "加入复习", en: "Add to review")
    public static let addToWordbook = L10nText(ko: "단어장에 추가", ja: "単語帳に追加", zh: "加入单词本", en: "Add to wordbook")
    public static let addedToWordbook = L10nText(ko: "단어장에 추가됨", ja: "単語帳に追加済み", zh: "已加入单词本", en: "Added to wordbook")
    public static let grade = L10nText(ko: "채점", ja: "採点", zh: "评分", en: "Grade")
    public static let save = L10nText(ko: "저장", ja: "保存", zh: "保存", en: "Save")
    public static let play = L10nText(ko: "재생", ja: "再生", zh: "播放", en: "Play")
    public static let clear = L10nText(ko: "지우기", ja: "消す", zh: "清除", en: "Clear")

    // Settings
    public static let language = L10nText(ko: "언어", ja: "言語", zh: "语言", en: "Language")
    public static let examType = L10nText(ko: "시험 종류", ja: "試験の種類", zh: "考试类型", en: "Exam")
    public static let time = L10nText(ko: "시각", ja: "時刻", zh: "时间", en: "Time")
    public static let newPerDay = L10nText(ko: "하루 새 한자", ja: "1日の新しい漢字", zh: "每日新汉字", en: "New kanji / day")
    public static let studyPlan = L10nText(ko: "학습 플랜", ja: "学習プラン", zh: "学习计划", en: "Study plan")
    public static let targetLevel = L10nText(ko: "목표 급수", ja: "目標レベル", zh: "目标级别", en: "Target level")
    public static let left = L10nText(ko: "남음", ja: "残り", zh: "剩余", en: "left")
    public static let notifDenied = L10nText(
        ko: "알림이 허용되지 않았습니다. 설정 앱에서 허용해 주세요.",
        ja: "通知が許可されていません。設定アプリで許可してください。",
        zh: "通知未被允许，请在系统设置中开启。",
        en: "Notifications are off. Enable them in the Settings app.")

    // Empty states
    public static let noKanjiFound = L10nText(
        ko: "해당하는 한자가 없어요", ja: "該当する漢字がありません", zh: "没有匹配的汉字", en: "No matching kanji")
    public static let wordbookEmpty = L10nText(
        ko: "단어장이 아직 비어 있어요", ja: "単語帳はまだ空です", zh: "单词本还是空的", en: "Your wordbook is empty")
    public static let delete = L10nText(ko: "삭제", ja: "削除", zh: "删除", en: "Delete")
    public static let flashcards = L10nText(ko: "카드 학습", ja: "カード学習", zh: "卡片学习", en: "Flashcards")
    public static let flashcardTapHint = L10nText(
        ko: "카드를 누르면 뒤집혀요", ja: "カードを押すと裏返ります", zh: "点击卡片翻面", en: "Press the card to flip it")
    public static let wordbookEmptyHint = L10nText(
        ko: "한자나 단어 화면에서 책갈피를 누르면\n여기에 모여요",
        ja: "漢字や単語の画面でしおりを押すと\nここに集まります",
        zh: "在汉字或单词页面点按书签\n就会收集到这里",
        en: "Tap the bookmark on a kanji or word\nto collect it here")

    // Study modes (worksheet / practice / test)
    public static let practice = L10nText(ko: "연습", ja: "練習", zh: "练习", en: "Practice")
    public static let test = L10nText(ko: "시험", ja: "テスト", zh: "测验", en: "Test")
    public static let next = L10nText(ko: "다음", ja: "次へ", zh: "下一个", en: "Next")
    public static let prev = L10nText(ko: "이전", ja: "前へ", zh: "上一个", en: "Previous")
    public static let done = L10nText(ko: "완료", ja: "完了", zh: "完成", en: "Done")
    public static let pass = L10nText(ko: "합격", ja: "合格", zh: "通过", en: "Pass")
    public static let fail = L10nText(ko: "불합격", ja: "不合格", zh: "没记住", en: "Fail")

    // Quiz (test what you learned)
    public static let quiz = L10nText(ko: "퀴즈", ja: "クイズ", zh: "测验", en: "Quiz")
    public static let quizRetry = L10nText(ko: "다시", ja: "再挑戦", zh: "再来", en: "Retry")
    public static let quizWordReading = L10nText(
        ko: "밑줄 친 단어의 읽기는?", ja: "＿＿の読み方は？", zh: "画线词语的读音是？", en: "Reading of the underlined word?")
    public static let quizOrthography = L10nText(
        ko: "밑줄 친 말을 한자로?", ja: "＿＿を漢字で書くと？", zh: "画线词语用汉字怎么写？", en: "Kanji for the underlined word?")
    public static let quizCloze = L10nText(
        ko: "빈칸에 들어갈 말은?", ja: "空欄に入る言葉は？", zh: "选择填入空格的词", en: "Fill in the blank")
    public static let quizUsage = L10nText(
        ko: "이 말을 바르게 쓴 문장은?", ja: "この言葉の使い方が正しい文は？",
        zh: "哪句话用得正确？", en: "Which sentence uses it correctly?")
    public static let quizFirstTry = L10nText(
        ko: "첫 시도 정답", ja: "一発正解", zh: "首次答对", en: "First-try correct")
    public static let quizCorrect = L10nText(ko: "정답!", ja: "正解！", zh: "答对了！", en: "Correct!")
    public static let quizWrong = L10nText(ko: "오답", ja: "不正解", zh: "答错了", en: "Incorrect")
    public static let quizDone = L10nText(ko: "퀴즈 완료!", ja: "クイズ完了！", zh: "测验完成！", en: "Quiz complete!")
    public static let quizAgain = L10nText(ko: "다시 풀기", ja: "もう一度", zh: "再来一次", en: "Play again")
    // Total number of questions in this quiz session, shown as prefix + count + unit.
    public static let quizNothingDue = L10nText(
        ko: "복습할 내용이 없어요\n학습 후 다시 열어보세요",
        ja: "復習する内容がありません\n学習してからまた開いてね",
        zh: "暂无需要复习的内容\n学习后再来吧", en: "Nothing to review yet\nStudy first, then come back")

    // 칸켄 / JLPT 문제 허브 (exam question hub)
    // Named for what it is: practice organised by the paper's 大問, drawn from
    // the whole selected level. It is not a timed sitting, which is why it
    // belongs under 학습 rather than beside the writing tests.
    // Ten 大問 now share the `.writing` render type, so the blurb has to come
    // from the section rather than from how it draws.
    public static let kankenKouseiDesc = L10nText(
        ko: "숙어의 구성 고르기", ja: "熟語の構成を選ぶ", zh: "选择词语的构成",
        en: "How the compound is built")
    public static let kankenGojiDesc = L10nText(
        ko: "잘못 쓰인 한자 고치기", ja: "誤って使われた漢字を正す",
        zh: "改正误用的汉字", en: "Fix the misused kanji")
    public static let kankenShikibetsuDesc = L10nText(
        ko: "세 낱말에 공통인 한자", ja: "三つの語に共通する漢字",
        zh: "三个词共同的汉字", en: "The kanji all three share")
    public static let kankenKyotsuDesc = L10nText(
        ko: "두 낱말에 공통인 한자", ja: "二つの語に共通する漢字",
        zh: "两个词共同的汉字", en: "The kanji both share")
    public static let kankenSanjiDesc = L10nText(
        ko: "세 글자 숙어 완성", ja: "三字熟語を完成させる",
        zh: "补全三字词", en: "Complete the three-kanji compound")
    public static let kankenDoonDesc = L10nText(
        ko: "밑줄 친 가타카나에 맞는 한자 고르기", ja: "傍線部のカタカナにあてはまる漢字を選べ",
        zh: "选出与画线片假名相符的汉字", en: "Pick the kanji for the underlined katakana")
    public static let kankenTsukuriDesc = L10nText(
        ko: "뜻에 맞는 숙어 만들기", ja: "意味に合う熟語を作る",
        zh: "组成符合意思的词语", en: "Build the compound for the meaning")
    public static let kankenGoselectDesc = L10nText(
        ko: "뜻에 맞는 낱말 고르기", ja: "意味に合う語を選ぶ",
        zh: "选择符合意思的词", en: "Pick the word for the definition")
    public static let kankenKotowazaDesc = L10nText(
        ko: "고사·속담 완성", ja: "故事・諺を完成させる",
        zh: "补全典故、谚语", en: "Complete the proverb")
    public static let kankenHyogaiDesc = L10nText(
        ko: "표외 읽기 고르기", ja: "表外の読みを選ぶ",
        zh: "选择表外读音", en: "Pick the non-standard reading")
    public static let kankenJukugoKunDesc = L10nText(
        ko: "한 글자의 훈독", ja: "一字の訓読み", zh: "单字的训读",
        en: "The single kanji's kun reading")
    public static let kankenIikaeDesc = L10nText(
        ko: "뜻이 가장 가까운 말", ja: "意味が最も近い語",
        zh: "意思最接近的词", en: "The closest in meaning")
    public static let kankenPassageDesc = L10nText(
        ko: "문장 속 한자어의 읽기", ja: "文中の漢字語の読み",
        zh: "文中汉字词的读音", en: "Reading of the word in the passage")
    public static let kankenYouhouDesc = L10nText(
        ko: "바르게 쓰인 문장 고르기", ja: "正しい使い方の文を選ぶ",
        zh: "选择用法正确的句子", en: "Pick the sentence that uses it right")
    public static let kankenGokeiseiDesc = L10nText(
        ko: "접두·접미어 고르기", ja: "接頭語・接尾語を選ぶ",
        zh: "选择前缀或后缀", en: "Pick the prefix or suffix")
    public static let kankenHitsujunDesc = L10nText(
        ko: "표시된 획이 몇 번째인지", ja: "示された画が何画目か",
        zh: "标记的笔画是第几笔", en: "Which stroke is marked")
    public static let kankenJukujikunDesc = L10nText(
        ko: "글자별로 읽지 않는 낱말", ja: "字ごとに読まない語の読み",
        zh: "整体读法的词", en: "Words read as a whole")
    public static let kankenHantaiDesc = L10nText(
        ko: "반대말 고르기", ja: "反対のことばを選ぶ",
        zh: "选择反义词", en: "Pick the opposite")
    public static let kankenHub = L10nText(
        ko: "칸켄 유형별 학습", ja: "漢検 出題形式別の学習",
        zh: "汉检题型学习", en: "Study by Kanken section")
    public static let jlptHub = L10nText(
        ko: "JLPT 유형별 학습", ja: "JLPT 出題形式別の学習",
        zh: "JLPT题型学习", en: "Study by JLPT section")
    public static let kankenContextDesc = L10nText(
        ko: "빈칸에 들어갈 알맞은 말 고르기", ja: "空欄に入る語を選ぶ", zh: "选出适合填入空格的词", en: "Choose the word that fits the blank")
    public static let kankenStrokesDesc = L10nText(
        ko: "한자의 총획수", ja: "総画数", zh: "总笔画数", en: "The kanji's stroke count")
    public static let kankenYojiDesc = L10nText(
        ko: "빈칸 한자 채우기·뜻", ja: "□に入る漢字・意味", zh: "填空汉字·意思", en: "Fill the missing kanji, pick the meaning")
    public static let kankenOkuriDesc = L10nText(
        ko: "올바른 오쿠리가나 표기", ja: "正しい送りがな", zh: "正确的送假名", en: "The correct okurigana")
    public static let kankenTaigiruiDesc = L10nText(
        ko: "반의어·유의어 고르기", ja: "対義語・類義語", zh: "反义词·近义词", en: "Antonym / synonym")
    public static let kankenOnKunDesc = L10nText(
        ko: "음독·훈독 고르기", ja: "音読み・訓読み", zh: "音读·训读", en: "On'yomi / kun'yomi")
    public static let yojiDictionary = L10nText(
        ko: "사자성어 사전", ja: "四字熟語辞典", zh: "四字成语词典", en: "Idiom dictionary")
    // The 四字熟語 browse tile's subtitle — a dictionary, not the fill-in quiz.
    public static let yojiSearchPrompt = L10nText(
        ko: "사자성어·읽기·뜻으로 검색", ja: "四字熟語・読み・意味で検索",
        zh: "按成语、读音、意思搜索", en: "Search idioms, readings, meanings")
    public static let noYojiFound = L10nText(
        ko: "사자성어를 찾을 수 없어요", ja: "四字熟語が見つかりません",
        zh: "找不到四字成语", en: "No idioms found")
    public static let allLevels = L10nText(ko: "전체", ja: "すべて", zh: "全部", en: "All")
    public static let kankenReadingDesc = L10nText(
        ko: "밑줄 친 한자어의 읽기", ja: "傍線部の読み", zh: "画线汉字词的读音", en: "Reading of the underlined word")
    public static let kankenRadicalDesc = L10nText(
        ko: "한자의 부수 고르기", ja: "漢字の部首", zh: "选择汉字的部首", en: "The kanji's radical")
    public static let kankenWritingDesc = L10nText(
        ko: "밑줄 친 가타카나를 한자로", ja: "傍線部のカタカナを漢字に直せ", zh: "把画线的片假名写成汉字",
        en: "Write the underlined katakana in kanji")
    public static let backToHub = L10nText(ko: "돌아가기", ja: "戻る", zh: "返回", en: "Back")
    public static let kankenSectionEmpty = L10nText(
        ko: "이 급수에는 아직 문제가 없어요",
        ja: "この級にはまだ問題がありません",
        zh: "该级别暂无题目", en: "No questions for this level yet")
    public static let worksheetExample = L10nText(ko: "예문", ja: "例文", zh: "例句", en: "Example")
    public static let alreadyKnow = L10nText(ko: "이미 알아요", ja: "知ってる", zh: "已经会了", en: "I know this")
    // Pictures that turn into kanji, and the closing recall round.
    public static let watchPictureQuiz = L10nText(ko: "그림 퀴즈", ja: "絵クイズ", zh: "看图测验", en: "Picture quiz")
    public static let otherKanji = L10nText(ko: "그 외", ja: "その他", zh: "其他", en: "Others")
    public static let pictureKanji = L10nText(ko: "그림으로 외우기", ja: "絵で覚える", zh: "看图记汉字", en: "Picture kanji")
    public static let pictureKanjiSub = L10nText(
        ko: "그림이 한자로 변해요", ja: "絵が漢字に変わる", zh: "图画变成汉字", en: "Drawings that turn into kanji")
    public static let showKanji = L10nText(ko: "한자 보기", ja: "漢字を見る", zh: "显示汉字", en: "Show the kanji")
    public static let hideKanji = L10nText(ko: "그림만 보기", ja: "絵だけ見る", zh: "只看图画", en: "Pictures only")
    public static let builtFrom = L10nText(ko: "이렇게 합쳐졌어요", ja: "組み合わせ", zh: "由这些组成", en: "Put together from")
    public static let studyQuizPicture = L10nText(
        ko: "이 그림은 어떤 한자?", ja: "この絵はどの漢字？", zh: "这幅图是哪个汉字？", en: "Which kanji is this picture?")
    public static let studyQuizPickKanji = L10nText(
        ko: "이 뜻의 한자는?", ja: "この意味の漢字は？", zh: "哪个汉字是这个意思？", en: "Which kanji means this?")
    public static let recallRound = L10nText(ko: "마무리 복습", ja: "仕上げの復習", zh: "最后复习", en: "Final recall")
    // Mini quiz mixed into the study deck.
    public static let worksheetQuiz = L10nText(ko: "확인 퀴즈", ja: "確認クイズ", zh: "小测验", en: "Quick check")
    public static let studyQuizMeaning = L10nText(
        ko: "이 한자의 뜻은?", ja: "この漢字の意味は？", zh: "这个汉字的意思是？", en: "What does this kanji mean?")
    public static let studyQuizOn = L10nText(
        ko: "이 한자의 음독은?", ja: "この漢字の音読みは？", zh: "这个汉字的音读是？", en: "On'yomi of this kanji?")
    public static let studyQuizKun = L10nText(
        ko: "이 한자의 훈독은?", ja: "この漢字の訓読みは？", zh: "这个汉字的训读是？", en: "Kun'yomi of this kanji?")
    public static let studyQuizStrokes = L10nText(
        ko: "이 한자는 몇 획?", ja: "この漢字は何画？", zh: "这个汉字几画？", en: "How many strokes?")
    public static let studyQuizRadical = L10nText(
        ko: "이 한자의 부수는?", ja: "この漢字の部首は？", zh: "这个汉字的部首是？", en: "What is the radical?")
    // 한자쓰기 테스트 (writing test)
    public static let reading = L10nText(ko: "읽기", ja: "読み", zh: "读音", en: "Reading")
    public static let writeRange = L10nText(
        ko: "출제 범위", ja: "出題範囲", zh: "出题范围", en: "Range")
    public static let favorites = L10nText(
        ko: "즐겨찾기", ja: "お気に入り", zh: "收藏", en: "Favorites")
    public static let hintShow = L10nText(
        ko: "힌트 보기", ja: "ヒントを見る", zh: "查看提示", en: "Show hint")
    public static let writeStartPos = L10nText(ko: "시작 위치", ja: "開始位置", zh: "起始位置", en: "Start from")
    public static let writeNewRange = L10nText(ko: "범위 다시 선택", ja: "範囲を選び直す", zh: "重新选范围", en: "Pick a new range")
    public static let unitCount = L10nText(ko: "자", ja: "字", zh: "字", en: " kanji")
    public static let noLessons = L10nText(ko: "오늘 배울 한자가 없어요", ja: "今日学ぶ漢字はありません", zh: "今天没有要学的汉字", en: "No new kanji today")

    // Writing
    public static let strokes = L10nText(ko: "획수", ja: "画数", zh: "笔画", en: "Strokes")
    public static let correct = L10nText(ko: "정답!", ja: "正解！", zh: "正确！", en: "Correct!")

    // Settings — reset progress
    public static let resetProgress = L10nText(ko: "학습 기록 초기화", ja: "学習記録をリセット", zh: "重置学习记录", en: "Reset progress")
    public static let resetProgressMessage = L10nText(
        ko: "모든 한자·단어 학습 기록과 단어장이 삭제됩니다. iCloud로 연결된 다른 기기에서도 지워지고, 되돌릴 수 없어요.",
        ja: "すべての漢字・単語の学習記録と単語帳が削除されます。iCloudでつながっているほかのデバイスからも消え、元に戻せません。",
        zh: "将删除所有汉字和单词的学习记录以及单词本。通过 iCloud 同步的其他设备上也会删除，且无法撤销。",
        en: "Deletes all kanji/word progress and your wordbook, also on your other devices that use iCloud. This can’t be undone.")
    public static let cancel = L10nText(ko: "취소", ja: "キャンセル", zh: "取消", en: "Cancel")
    // Study-done gate: shown when today's goal is met and 학습하기 is tapped again.
    public static let reset = L10nText(ko: "초기화", ja: "リセット", zh: "重置", en: "Reset")

    // Practice — level filter
    public static let level = L10nText(ko: "급수", ja: "レベル", zh: "级别", en: "Level")

    // Home plan (level + date range → per-day goal)
    public static let perDayGoal = L10nText(ko: "하루 목표", ja: "1日の目標", zh: "每日目标", en: "Daily goal")
    public static let perDayUnit = L10nText(ko: "자", ja: "字", zh: "字", en: "/day")
    // Plan mode: set by goal date, or by fixed daily count.

    // Streak + today's goal
    public static let streak = L10nText(ko: "연속", ja: "連続", zh: "连续", en: "Streak")

    // Bookmarks
    public static let bookmark = L10nText(ko: "북마크", ja: "ブックマーク", zh: "收藏", en: "Bookmark")
}
