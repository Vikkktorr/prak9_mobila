# Shop API + Flutter App

## Структура

- `api` — Node.js API с JWT авторизацией, регистрацией, каталогом и корзиной.
- `shop_app` — Flutter-клиент, который работает с этим API.

## Запуск API

```bash
cd api
npm install
npm start
```

API поднимается на `http://localhost:4000`.

## Запуск Flutter

```bash
cd shop_app
flutter pub get
flutter run
```

По умолчанию в Flutter используется URL `http://10.0.2.2:4000` (Android-эмулятор).

Если запускаете не на Android-эмуляторе, измените `ApiClient.baseUrl` в `shop_app/lib/main.dart`:

- Windows/macOS/Linux desktop: `http://localhost:4000`
- iOS Simulator: `http://localhost:4000`
- Android real device: `http://<IP_вашего_ПК>:4000`
