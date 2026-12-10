import Foundation

struct DhikrPhrase: Identifiable, Hashable, Codable {
    let id: String
    let arabic: String
    let transliteration: String
    let meaning: String
    let ergonomicCue: String
}

struct DailyAyah: Identifiable, Hashable {
    let id: String
    let arabic: String
    let translation: String
    let reference: String
}

enum ContextualDhikr {
    /// Crisp short Tasbih for 0–12s waits & quick Mouseclick Whispers.
    static func shortPhrases(for date: Date = Date()) -> [DhikrPhrase] {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 4..<12:
            return [
                DhikrPhrase(id: "subhanallah_bihamdihi", arabic: "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ", transliteration: "SubhanAllahi wa bihamdihi", meaning: "Glory and praise be to Allah", ergonomicCue: "Soften shoulders · Morning breath"),
                DhikrPhrase(id: "alhamdulillah", arabic: "الْحَمْدُ لِلَّهِ", transliteration: "Alhamdulillah", meaning: "All praise is due to Allah", ergonomicCue: "Inhale gently for 4s")
            ]
        case 12..<17:
            return [
                DhikrPhrase(id: "subhanallah", arabic: "سُبْحَانَ اللَّهِ", transliteration: "SubhanAllah", meaning: "Glory be to Allah", ergonomicCue: "Unclench jaw · Slow exhale"),
                DhikrPhrase(id: "alhamdulillah_mid", arabic: "الْحَمْدُ لِلَّهِ", transliteration: "Alhamdulillah", meaning: "All praise is due to Allah", ergonomicCue: "Rest wrists · Blink slowly"),
                DhikrPhrase(id: "allahuakbar", arabic: "اللَّهُ أَكْبَرُ", transliteration: "Allahu Akbar", meaning: "Allah is the Greatest", ergonomicCue: "Lift gaze 6m away")
            ]
        case 17..<21:
            return [
                DhikrPhrase(id: "astaghfirullah", arabic: "أَسْتَغْفِرُ اللَّهَ", transliteration: "Astaghfirullah", meaning: "I seek Allah's forgiveness", ergonomicCue: "Drop shoulders · Gentle exhale"),
                DhikrPhrase(id: "alhamdulillah_eve", arabic: "الْحَمْدُ لِلَّهِ", transliteration: "Alhamdulillah", meaning: "All praise is due to Allah", ergonomicCue: "Unhurried breath")
            ]
        default:
            return [
                DhikrPhrase(id: "lailaha", arabic: "لَا إِلَٰهَ إِلَّا اللَّهُ", transliteration: "La ilaha illallah", meaning: "None is worthy of worship except Allah", ergonomicCue: "Slow blink · Rest shoulders"),
                DhikrPhrase(id: "subhanallah_azeem", arabic: "سُبْحَانَ اللَّهِ الْعَظِيمِ", transliteration: "SubhanAllahi al-Azim", meaning: "Glory be to Allah, the Mighty", ergonomicCue: "Deep inhale · Calm stillness")
            ]
        }
    }

    /// Deeper contextual Duas surfaced naturally during 12–22s waits.
    static func deeperPhrases(for date: Date = Date()) -> [DhikrPhrase] {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 4..<12:
            return [
                DhikrPhrase(id: "rabbi_zidni", arabic: "رَبِّ زِدْنِي عِلْمًا", transliteration: "Rabbi zidni 'ilma", meaning: "My Lord, increase me in knowledge", ergonomicCue: "Blink slowly · Calm focus")
            ]
        case 12..<17:
            return [
                DhikrPhrase(id: "ishrah", arabic: "رَبِّ اشْرَحْ لِي صَدْرِي", transliteration: "Rabbi ishrah li sadri", meaning: "My Lord, expand my chest", ergonomicCue: "Sit tall · Rest wrists"),
                DhikrPhrase(id: "la_hawla", arabic: "لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ", transliteration: "La hawla wa la quwwata illa billah", meaning: "No power except through Allah", ergonomicCue: "Release tension · Blink twice")
            ]
        case 17..<21:
            return [
                DhikrPhrase(id: "salawat", arabic: "اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ", transliteration: "Allahumma salli 'ala Muhammad", meaning: "Send peace upon Muhammad", ergonomicCue: "Soften gaze · Breathe"),
                DhikrPhrase(id: "hasbunallah", arabic: "حَسْبُنَا اللَّهُ وَنِعْمَ الْوَكِيلُ", transliteration: "HasbunAllahu wa ni'mal wakeel", meaning: "Allah is sufficient for us", ergonomicCue: "Rest eyes · Unhurried breath")
            ]
        default:
            return [
                DhikrPhrase(id: "afuw", arabic: "اللَّهُمَّ إِنَّكَ عَفُوٌّ فَاعْفُ عَنِّي", transliteration: "Allahumma innaka 'afuwwun fa'fu 'anni", meaning: "O Allah, You love pardon, so pardon me", ergonomicCue: "Quiet breath · Soften eyes")
            ]
        }
    }

    static func phrases(for date: Date = Date()) -> [DhikrPhrase] {
        shortPhrases(for: date) + deeperPhrases(for: date)
    }

    static let ayahs: [DailyAyah] = [
        DailyAyah(
            id: "rad_28",
            arabic: "أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ",
            translation: "Verily, in the remembrance of Allah do hearts find rest.",
            reference: "Ar-Ra'd 13:28"
        ),
        DailyAyah(
            id: "sharh_5",
            arabic: "فَإِنَّ مَعَ الْعُسْرِ يُسْرًا",
            translation: "Indeed, with hardship comes ease.",
            reference: "Ash-Sharh 94:5"
        ),
        DailyAyah(
            id: "baqarah_186",
            arabic: "فَإِنِّي قَرِيبٌ ۖ أُجِيبُ دَعْوَةَ الدَّاعِ إِذَا دَعَانِ",
            translation: "Indeed, I am near. I respond to the call of the supplicant when they call upon Me.",
            reference: "Al-Baqarah 2:186"
        ),
        DailyAyah(
            id: "talaq_3",
            arabic: "وَمَن يَتَوَكَّلْ عَلَى اللَّهِ فَهُوَ حَسْبُهُ",
            translation: "Whoever puts their trust in Allah — He is sufficient for them.",
            reference: "At-Talaq 65:3"
        ),
        DailyAyah(
            id: "baqarah_152",
            arabic: "فَاذْكُرُونِي أَذْكُرْكُمْ وَاشْكُرُوا لِي",
            translation: "So remember Me; I will remember you. And be grateful to Me.",
            reference: "Al-Baqarah 2:152"
        ),
        DailyAyah(
            id: "duha_5",
            arabic: "وَلَسَوْفَ يُعْطِيكَ رَبُّكَ فَتَرْضَىٰ",
            translation: "And your Lord is going to give you, and you will be satisfied.",
            reference: "Ad-Duha 93:5"
        ),
        DailyAyah(
            id: "hadid_4",
            arabic: "وَهُوَ مَعَكُمْ أَيْنَ مَا كُنتُمْ",
            translation: "And He is with you wherever you are.",
            reference: "Al-Hadid 57:4"
        )
    ]

    static func ayahOfTheDay(for date: Date = Date()) -> DailyAyah {
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        return ayahs[(dayOfYear - 1) % ayahs.count]
    }
}
