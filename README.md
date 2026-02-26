# AggieBrief

Texas A&M University's interview preparation and post-analysis platform powered by AWS and Anthropic Claude.

## What It Does

AggieBrief is a web app built for Texas A&M interviewers to streamline the full interview lifecycle:

- **Pre-interview preparation** — Schedule an interview and automatically receive an AI-generated brief with a company overview, suggested questions, and conversation flow based on the interviewee's background.
- **Interviewee packets** — Generate and email a pre-interview packet to the interviewee with organization context and foundational questions.
- **Post-interview analysis** — Upload a transcript after the interview and get AI-generated insights including key themes, opportunities, challenges, notable quotes, follow-up actions, and a sentiment score.
- **Insights dashboard** — View aggregate data across all interviews to track trends and preparation efficiency over time.

Access is restricted to `@tamu.edu` email addresses.

---

## Tech Stack

| Layer | Technology |
|-------|------------|
| Framework | Flutter Web |
| Backend | AWS API Gateway + Lambda + Anthropic Claude |

---

## Setup

### Prerequisites

- Flutter SDK ≥ 3.0.0 — [Install Flutter](https://docs.flutter.dev/get-started/install)
- Dart ≥ 3.0.0

### Install

```bash
git clone https://github.com/your-org/aggiebrief
cd aggiebrief
flutter pub get
```

### Run

```bash
flutter run -d chrome --web-renderer html
```

### Build for Production

```bash
flutter build web --release --web-renderer html
```

---

## License

MIT © Texas A&M University — AggieBrief Team
