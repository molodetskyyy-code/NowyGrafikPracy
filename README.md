# Grafik+

Wersja internetowa Grafiku Pracy. Zawiera grafik zmian, statystyki godzin i wynagrodzeń oraz import i eksport arkuszy Excel. Grafik, stawki i notatki zapisują się w bazie przeglądarki na tym urządzeniu.

## GitHub Pages

W repozytorium otwórz **Settings → Pages**, a następnie ustaw **Source → GitHub Actions**. W zakładce **Actions** uruchom **Grafik+ · GitHub Pages** i poczekaj na zakończenie publikacji. Późniejsze zmiany na głównej gałęzi uruchamiają wdrożenie automatycznie.

## Pierwsze otwarcie

Kliknij nagłówek pracownika w grafiku, aby wpisać jego imię i stawkę. Jeśli korzystasz z wersji mobilnej, zapisz w niej plik Excel i wczytaj go w zakładce **Excel** na stronie. Format `Grafik` przenosi osoby przypisane do godzin zmian. Stawki, notatki i przerwy uzupełnia się osobno.

## Uruchomienie lokalne

Wymagany jest aktualny stabilny Flutter z Dartem co najmniej 3.13.3.

```sh
flutter pub get
dart run sqflite_common_ffi_web:setup
flutter run -d chrome
```

Mechanizm budowania generuje pliki SQLite dla przeglądarki i publikuje zawartość `build/web`.
