/** @type {import('tailwindcss').Config} */
export default {
  content: [
    "./index.html",
    "./src/**/*.{js,ts,jsx,tsx}",
  ],
  theme: {
    extend: {
      colors: {
        background: "#0a0a0a",
        primary: "#9945FF",
        secondary: "#14F195",
        accent: "#00C2FF",
      },
      animation: {
        'glow': 'glow 2s ease-in-out infinite alternate',
      },
      keyframes: {
        glow: {
          '0%': { boxShadow: '0 0 5px rgba(153, 69, 255, 0.2), 0 0 10px rgba(153, 69, 255, 0.2)' },
          '100%': { boxShadow: '0 0 20px rgba(153, 69, 255, 0.6), 0 0 40px rgba(153, 69, 255, 0.4)' },
        }
      }
    },
  },
  plugins: [],
}
