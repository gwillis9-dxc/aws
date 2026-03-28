/** @type {import('tailwindcss').Config} */
module.exports = {
  content: ['./src/**/*.{js,ts,jsx,tsx,mdx}'],
  theme: {
    extend: {
      colors: {
        dxc: {
          purple: '#5F249F',
          light: '#8A4FC7',
          dark: '#3B0D6B',
        },
      },
    },
  },
  plugins: [],
}
