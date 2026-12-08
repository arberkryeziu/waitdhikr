/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  theme: {
    extend: {
      fontFamily: {
        sans: ['"Plus Jakarta Sans"', 'system-ui', 'sans-serif'],
        serif: ['"Cormorant Garamond"', 'Georgia', 'serif'],
        arabic: ['"Amiri"', 'serif'],
      },
      colors: {
        obsidian: '#0D0F12',
        sanctuary: '#14171C',
        gold: '#E6C98B',
        sage: '#9EB8A5',
        ivory: '#F4EFE6',
      },
    },
  },
  plugins: [],
};
