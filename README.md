<p align="center">
  <img src="assets/images/icon.png" width="140" alt="Club 1964 logo">
</p>

<h1 align="center">Zoop by Club 1964</h1>

<p align="center">
  A private health app for your WHOOP band on iPhone.<br>
  No subscription. No account. Your data stays on your phone.
</p>

<p align="center">
  <a href="https://github.com/ashiqNashraf/Club1964-App/releases/tag/club1964-latest"><img src="https://img.shields.io/badge/iPhone-Download%20IPA-E8B84B?style=for-the-badge&logo=apple&logoColor=050A33&labelColor=F4F1EA" alt="Download for iPhone"></a>
</p>

| <img src="screenshots/today.png" width="170" alt="Today"> | <img src="screenshots/sleep.png" width="170" alt="Sleep"> | <img src="screenshots/health.png" width="170" alt="Health"> | <img src="screenshots/heart-rate.png" width="170" alt="Resting heart rate"> | <img src="screenshots/strain.png" width="170" alt="Strain"> |
|:--:|:--:|:--:|:--:|:--:|
| Today | Sleep | Health | Heart rate | Strain |

## Gold Night design

Deep navy screens, gold headings and the Club 1964 logo. Dark mode is the default;
light mode is still in Settings. Home-screen and lock-screen widgets use the same colours.

## What it does

- **Bands:** WHOOP 4.0, 5.0 and MG over Bluetooth, plus any standard Bluetooth heart-rate strap for workouts.
- **Recovery and sleep:** recovery score, sleep stages (deep, REM, light, awake), sleep need, HRV, resting heart rate, respiratory rate.
- **Strain and activity:** day strain, heart-rate zones, workouts with GPS routes, steps and calories.
- **Apple Health:** writes sleep stages, heart rate, HRV, resting heart rate, respiratory rate, active energy and workouts.
- **AI Coach:** ask questions about your own data. Agents can look things up in your history.
- **Widgets:** recovery, sleep, overnight, vitals and battery widgets, plus Live Activities.

Everything is calculated on the phone.

## Install on iPhone

1. Download **Club1964-unsigned.ipa** from the [latest release](https://github.com/ashiqNashraf/Club1964-App/releases/tag/club1964-latest).
2. Install it with [Sideloadly](https://sideloadly.io) or [AltStore](https://altstore.io) using your Apple ID.
3. On the iPhone: **Settings → General → VPN & Device Management**, then trust your Apple ID.
4. Open the app, allow Bluetooth and pair your band.

With a free Apple ID the app must be re-signed every 7 days.

## Apple Health

In the app go to **Settings → Apple Health**, turn on **Write to Apple Health**, allow every
category, then tap **Sync now**. iOS only lets apps write health data while the phone is
unlocked, so new data appears the next time you open the phone.

## AI Coach

The coach is off until you pick a provider in **Settings → Coach**:

- **OpenRouter** or **ChatGPT** sign-in (easiest)
- any **OpenAI-compatible** provider with your own key and model
- **Ollama / LM Studio** on your own computer (use its network IP and allow Local Network)
- **Apple on-device** model: chat only, no agents

Agents need a model that supports tool calling.

## WHOOP firmware warning

Do not reconnect your band to the official WHOOP app. It can install firmware updates
automatically, and reports on WHOOP 5.0 / MG firmware **50.43.1.0** and **50.43.2.0**
describe blocked data access for third-party apps.

## Privacy

Nothing leaves your phone unless you turn on a feature that needs it, such as Apple Health
export or an AI Coach provider. Details in [PRIVACY.md](PRIVACY.md).

## Disclaimer

Not a medical device. Not affiliated with or endorsed by WHOOP or any device maker.
Product names are trademarks of their owners and are used only to describe compatibility.

## License

AGPL-3.0, see [LICENSE](LICENSE). This is a modified version of open-source software;
the original copyright and attribution notices are kept in [NOTICE](NOTICE).
