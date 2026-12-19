import type { CapacitorConfig } from "@capacitor/cli"

const config: CapacitorConfig = {
  appId: "online.eany.notingen",
  appName: "NOTINGEN",
  webDir: "www",
  server: {
    // LiveView backend — do not use cleartext.
    url: "https://notingen.com",
    cleartext: false,
    allowNavigation: ["notingen.com", "www.notingen.com", "*.notingen.com"],
  },
  android: {
    allowMixedContent: false,
  },
  plugins: {
    SplashScreen: {
      launchAutoHide: true,
      backgroundColor: "#FFF7ED",
    },
  },
}

export default config
