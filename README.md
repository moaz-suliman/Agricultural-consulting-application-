# 🌱 Green Land

An agricultural consulting mobile app built with **Flutter** that connects **farmers** with **agricultural engineers**. Every user can publish posts on the home page, request or give consultations, and chat directly with other users.

> 🎓 This is my university graduation project and the first large Flutter project I have built.

---

## 📑 Table of Contents

- [Features](#-features)
- [User Roles](#-user-roles)
- [Screenshots](#-screenshots)
- [Tech Stack](#-tech-stack)
- [Getting Started](#-getting-started)
- [Demo Accounts](#-demo-accounts)
- [Project Structure Note](#-project-structure-note)
- [Future Improvements](#-future-improvements)
- [Contributing](#-contributing)

---

## ✨ Features

- Sign up and log in.
- Publish posts (text and images) on the home page.
- Request agricultural consultations and respond to them.
- Private messaging between farmers and engineers.
- Notifications for new interactions and messages.
- Editable user profile and a settings page.
- Admin account for managing users and content.

## 👥 User Roles

| Role | Description |
|---|---|
| 🧑‍🌾 **Farmer** | Posts farming problems and asks engineers for advice. |
| 👨‍🔬 **Agricultural Engineer** | Provides consultations and shares expertise. |
| 🛡️ **Admin** | Manages users and content. |

## 📸 Screenshots

| Log in | Sign up | Home |
|:---:|:---:|:---:|
| <img src="https://github.com/user-attachments/assets/c019ca0f-f286-4e8b-814b-0afe855db307" width="220"/> | <img src="https://github.com/user-attachments/assets/d9545c20-0ef3-4fc7-b65f-ba19de22c228" width="220"/> | <img src="https://github.com/user-attachments/assets/19107180-b507-4ad1-9eef-6bd19feabfcc" width="220"/> |

| Create post | Create post (2) | Consultation |
|:---:|:---:|:---:|
| <img src="https://github.com/user-attachments/assets/c9935f2a-1c5a-4c28-89ef-aad3d92f257c" width="220"/> | <img src="https://github.com/user-attachments/assets/adf85dac-b2da-48c1-a7fc-505aa16a9050" width="220"/> | <img src="https://github.com/user-attachments/assets/30e89520-7489-4e8a-91e9-228411da46b3" width="220"/> |

| Settings | Profile | Notifications | Messages |
|:---:|:---:|:---:|:---:|
| <img src="https://github.com/user-attachments/assets/fcdee1c8-1435-4de2-a049-d28a0955c13e" width="170"/> | <img src="https://github.com/user-attachments/assets/9d477f9f-207f-4c00-a7cd-1bc6e0244f7b" width="170"/> | <img src="https://github.com/user-attachments/assets/1bdf9b56-2d6a-4582-9931-c25df7e7e2ed" width="170"/> | <img src="https://github.com/user-attachments/assets/d3ec787d-8ad9-4245-ae8f-0b6d86129cbc" width="170"/> |

## 🛠 Tech Stack

- **Flutter** and **Dart** for the UI.
- Backend service for authentication and data — *(add what you actually used, e.g. Firebase or a REST API)*.

## 🚀 Getting Started

**Prerequisites:** [Flutter SDK](https://docs.flutter.dev/get-started/install) and an emulator or a physical device.

```bash
# 1. Clone the repository
git clone https://github.com/<your-username>/green_land.git
cd green_land

# 2. Install dependencies
flutter pub get

# 3. Run the app
flutter run
```

## 🔑 Demo Accounts

These are test accounts for demonstration only.

| Role | Email | Password |
|---|---|---|
| Farmer | `Farmer@farmer.com` | `Asd#1234` |
| Agricultural Engineer | `Agricultural@engineer.com` | `Asd#1234` |
| Admin | *(to be added)* | *(to be added)* |

---

## 🧱 Project Structure Note

I built this project as my university graduation project, and it was the first large Flutter app I had ever worked on. Because of that, **I did not follow any architectural design pattern** (such as MVVM, BLoC, or Clean Architecture). Here is what that means in practice.

### Current state

- **Mixed files:** UI code, business logic, and data/API calls often live in the same files instead of separate layers.
- **Local state management:** State is mostly handled inside the widgets themselves (mainly with `setState`), with no central state management layer.
- **Tight coupling:** Screens call each other and call services directly, so changing one part can affect others.
- **Duplicated code:** Some widgets and functions are repeated in several places instead of being reusable components.

### Consequences

| Impact | Explanation |
|---|---|
| 🔧 Hard to maintain | Changing one feature may require editing several files. |
| 🧪 Hard to test | Logic cannot be tested separately from the UI. |
| 📈 Hard to scale | Every new feature adds more complexity. |
| 👥 Hard to collaborate | Developers can easily conflict when editing the same files. |

> I am documenting this for transparency. The app is fully functional, and my main goal was to learn and deliver a complete working product.

## 🗺 Future Improvements

I plan to move to a feature-first structure like this:

```
lib/
├── core/                 # constants, colors, themes, utilities
│   ├── constants/
│   ├── theme/
│   └── utils/
├── shared/               # reusable UI components
│   └── widgets/
└── features/
    ├── auth/
    │   ├── data/         # API calls, models, repositories
    │   ├── logic/        # state management (Cubit / Bloc / Provider)
    │   └── presentation/ # screens and widgets
    ├── posts/
    ├── consultation/
    ├── chat/
    ├── notifications/
    ├── profile/
    └── settings/
```

Planned steps:

1. **Separate models** from the screens.
2. **Move API/backend calls** into a dedicated repository/service layer.
3. **Adopt a state management solution** (such as `flutter_bloc`, `Provider`, or `Riverpod`) and move the logic into it.
4. **Extract duplicated widgets** into `shared/widgets`.
5. **Add tests** for the logic once it is separated.
6. **Adopt a clear routing solution** (such as `go_router`).

I will refactor **one feature at a time** (starting with `auth`) rather than rewriting the whole project at once.

## 🤝 Contributing

Contributions are welcome, especially help with the refactoring described above:

1. Fork the repository.
2. Create a new branch: `git checkout -b feature/your-feature-name`
3. Submit your changes through a Pull Request.

---

<p align="center">Made with ❤️ and Flutter</p>
