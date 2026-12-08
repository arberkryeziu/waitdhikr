export interface DhikrPhrase {
  id: string;
  arabic: string;
  transliteration: string;
  meaning: string;
}

export interface DailyAyah {
  id: string;
  arabic: string;
  translation: string;
  reference: string;
}

export function getContextualDhikr(date: Date = new Date()): {
  periodLabel: string;
  phrases: DhikrPhrase[];
} {
  const hour = date.getHours();

  if (hour >= 4 && hour < 12) {
    return {
      periodLabel: 'Morning · Contextual',
      phrases: [
        { id: 'bihamdihi', arabic: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ', transliteration: 'SubhanAllahi wa bihamdihi', meaning: 'Glory and praise be to Allah' },
        { id: 'zidni', arabic: 'رَبِّ زِدْنِي عِلْمًا', transliteration: "Rabbi zidni 'ilma", meaning: 'My Lord, increase me in knowledge' },
        { id: 'alhamdulillah', arabic: 'الْحَمْدُ لِلَّهِ', transliteration: 'Alhamdulillah', meaning: 'All praise is due to Allah' },
      ],
    };
  }

  if (hour >= 12 && hour < 17) {
    return {
      periodLabel: 'Midday · Contextual',
      phrases: [
        { id: 'subhanallah', arabic: 'سُبْحَانَ اللَّهِ', transliteration: 'SubhanAllah', meaning: 'Glory be to Allah' },
        { id: 'ishrah', arabic: 'رَبِّ اشْرَحْ لِي صَدْرِي', transliteration: 'Rabbi ishrah li sadri', meaning: 'My Lord, expand my chest' },
        { id: 'allahuakbar', arabic: 'اللَّهُ أَكْبَرُ', transliteration: 'Allahu Akbar', meaning: 'Allah is the Greatest' },
        { id: 'lahawla', arabic: 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ', transliteration: 'La hawla wa la quwwata illa billah', meaning: 'No power except through Allah' },
      ],
    };
  }

  if (hour >= 17 && hour < 21) {
    return {
      periodLabel: 'Evening · Contextual',
      phrases: [
        { id: 'astaghfirullah', arabic: 'أَسْتَغْفِرُ اللَّهَ', transliteration: 'Astaghfirullah', meaning: "I seek Allah's forgiveness" },
        { id: 'salawat', arabic: 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ', transliteration: "Allahumma salli 'ala Muhammad", meaning: 'Send peace upon Muhammad' },
        { id: 'hasbunallah', arabic: 'حَسْبُنَا اللَّهُ وَنِعْمَ الْوَكِيلُ', transliteration: "HasbunAllahu wa ni'mal wakeel", meaning: 'Allah is sufficient for us' },
      ],
    };
  }

  return {
    periodLabel: 'Night · Contextual',
    phrases: [
      { id: 'afuw', arabic: 'اللَّهُمَّ إِنَّكَ عَفُوٌّ فَاعْفُ عَنِّي', transliteration: "Allahumma innaka 'afuwwun fa'fu 'anni", meaning: 'O Allah, You love pardon, so pardon me' },
      { id: 'lailaha', arabic: 'لَا إِلَٰهَ إِلَّا اللَّهُ', transliteration: 'La ilaha illallah', meaning: 'None is worthy of worship except Allah' },
      { id: 'azeem', arabic: 'سُبْحَانَ اللَّهِ الْعَظِيمِ', transliteration: 'SubhanAllahi al-Azim', meaning: 'Glory be to Allah, the Mighty' },
    ],
  };
}

const AYAHS: DailyAyah[] = [
  {
    id: 'rad_28',
    arabic: 'أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ',
    translation: 'Verily, in the remembrance of Allah do hearts find rest.',
    reference: "Ar-Ra'd 13:28",
  },
  {
    id: 'sharh_5',
    arabic: 'فَإِنَّ مَعَ الْعُسْرِ يُسْرًا',
    translation: 'Indeed, with hardship comes ease.',
    reference: 'Ash-Sharh 94:5',
  },
  {
    id: 'baqarah_186',
    arabic: 'فَإِنِّي قَرِيبٌ ۖ أُجِيبُ دَعْوَةَ الدَّاعِ إِذَا دَعَانِ',
    translation: 'Indeed, I am near. I respond to the call of the supplicant when they call upon Me.',
    reference: 'Al-Baqarah 2:186',
  },
  {
    id: 'talaq_3',
    arabic: 'وَمَن يَتَوَكَّلْ عَلَى اللَّهِ فَهُوَ حَسْبُهُ',
    translation: 'Whoever puts their trust in Allah — He is sufficient for them.',
    reference: 'At-Talaq 65:3',
  },
  {
    id: 'baqarah_152',
    arabic: 'فَاذْكُرُونِي أَذْكُرْكُمْ وَاشْكُرُوا لِي',
    translation: 'So remember Me; I will remember you. And be grateful to Me.',
    reference: 'Al-Baqarah 2:152',
  },
  {
    id: 'duha_5',
    arabic: 'وَلَسَوْفَ يُعْطِيكَ رَبُّكَ فَتَرْضَىٰ',
    translation: 'And your Lord is going to give you, and you will be satisfied.',
    reference: 'Ad-Duha 93:5',
  },
  {
    id: 'hadid_4',
    arabic: 'وَهُوَ مَعَكُمْ أَيْنَ مَا كُنتُمْ',
    translation: 'And He is with you wherever you are.',
    reference: 'Al-Hadid 57:4',
  },
];

export function getAyahOfTheDay(date: Date = new Date()): DailyAyah {
  const start = new Date(date.getFullYear(), 0, 0);
  const diff = date.getTime() - start.getTime();
  const dayOfYear = Math.floor(diff / (1000 * 60 * 60 * 24));
  return AYAHS[Math.abs(dayOfYear) % AYAHS.length];
}

export interface WaitScenario {
  id: string;
  label: string;
  durationSec: number;
  prompt: string;
  streamLines: string[];
}

export const WAIT_SCENARIOS: WaitScenario[] = [
  {
    id: 'replit',
    label: 'Replit Agent',
    durationSec: 15,
    prompt: 'Replit Agent · Building your Ramadan app...',
    streamLines: [
      'Planning routes & schema...',
      'Crafting calm components...',
      'Running build & live preview...',
      'Ready. 15 seconds reclaimed from distraction.',
    ],
  },
  {
    id: 'claude',
    label: 'Claude',
    durationSec: 14,
    prompt: 'Claude · Thinking through your architecture...',
    streamLines: [
      'Reading project context...',
      'Refining trade-offs & edge cases...',
      'Drafting concise recommendation...',
      'Ready.',
    ],
  },
  {
    id: 'chatgpt',
    label: 'ChatGPT',
    durationSec: 14,
    prompt: 'ChatGPT · Reasoning...',
    streamLines: [
      'Reviewing notes...',
      'Structuring a clear reply...',
      'Ready.',
    ],
  },
  {
    id: 'cli',
    label: 'Terminal',
    durationSec: 12,
    prompt: '$ waitdhikr npm run build',
    streamLines: [
      'transforming modules...',
      'bundling production assets...',
      '✓ built cleanly.',
    ],
  },
];
