<div align="center">
  <img src="assets/logo.png" alt="Логотип Slirql" width="128" height="128" />
  <h1>Slirql</h1>
  <p><strong>Лёгкий и быстрый двухуровневый скрыватель значков строки меню для macOS 27+ (Golden Gate).</strong></p>

  <p>
    <img src="https://img.shields.io/badge/macOS-27.0%2B%20(Golden%20Gate)-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 27.0+" />
    <img src="https://img.shields.io/badge/Arch-Apple%20Silicon-blue?style=flat-square" alt="Apple Silicon" />
    <img src="https://img.shields.io/badge/Swift-5.9%2B%20%7C%20AppKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift & AppKit" />
    <img src="https://img.shields.io/badge/Version-0.2.0-FFCC00?style=flat-square" alt="Version 0.2.0" />
    <img src="https://img.shields.io/badge/License-MIT-green?style=flat-square" alt="MIT License" />
  </p>
</div>

---

## Зачем нужен Slirql?

Строка меню на macOS быстро превращается в свалку значков, а с выходом **macOS 27 (Golden Gate)** ситуация усугубилась: Apple полностью переписала архитектуру строки меню, объединив значки из отдельных окон в единый слой WindowServer.

Из-за этого привычные менеджеры строки меню, рассчитанные на старый механизм (`CGWindowListCopyWindowInfo` и манипуляцию отдельными окнами), **перестали работать или начали сбоить**:
- **Ice** — зависает на бесконечном «Loading menu bar items...» и не может скрыть иконки.
- **Hidden Bar** (особенно версия из Mac App Store и старые сборки) — переключатель щёлкает, но сами значки остаются видимыми.
- **Bartender 6** и более ранние версии — выдают ошибки доступа и несовместимы с новой вёрсткой (а переход на новую версию требует платного апгрейда).

**Slirql** создан специально для новой архитектуры **macOS 27+** и работает **корректно и стабильно**:
- вместо устаревших трюков с отдельными окнами использует нативную интеграцию с **`MenuBarClientCore`** в macOS 27+;
- определяет расположение значков напрямую по координатам Accessibility без постоянного опроса в фоне и без мерцания иконок;
- предлагает **двухуровневую систему скрытия**, замаскированную под аккуратные пиктограммы **птичьих лапок** (`NSImage` template — автоматически подстраиваются под светлую и тёмную тему), и написан на чистом **Swift + AppKit** без сторонних зависимостей.

---

## Как это работает

Slirql делит строку меню на три зоны с помощью двух переключателей-лапок (**Primary** и **Secondary**):

<div align="center">
  <img src="assets/menubar-preview.png" alt="Три состояния строки меню в Slirql" width="760" />
</div>

1. **Свёрнуто (Collapsed)** — видны только значки **Always Visible** и основная лапка **Primary** (смотрит влево). Вторая лапка (**Secondary**) в этом состоянии занимает ровно **0 px**.
2. **Открыт 1-й уровень (Tier 1 Expanded)** — клик по основной лапке показывает обычные скрытые значки (**Hidden**) и вторую лапку **Secondary**.
3. **Открыт 2-й уровень (Tier 2 Expanded)** — клик по второй лапке раскрывает редко используемые значки (**Deep Hidden**).

---

## Возможности

| Функция | Описание |
| :--- | :--- |
| **Два уровня скрытия** | Отделяйте повседневные скрытые утилиты (Tier 1) от совсем редких значков (Tier 2). |
| **0 px для второй лапки** | Когда 1-й уровень свёрнут, вторая лапка полностью исчезает и не тратит место в строке меню. |
| **Сортировка через `⌘`-Drag** | Зажмите `⌘` и перетащите любой значок или лапку на нужное место — зоны определяются автоматически по экранным координатам без ручных списков. |
| **Таймер автоскрытия** | Автоматически сворачивает строку меню через заданную паузу (`Never`, `3s`, `5s`, `10s`, `15s`, `30s`) после ухода курсора. |
| **Восстановление после сна** | Корректно пересчитывает и восстанавливает видимость значков после выхода из сна или смены экранов. |
| **Ноль зависимостей** | Чистый Swift Package Manager (`SlirqlCore` + `SlirqlApp`), без Electron и сторонних библиотек. |

---

## Требования

- **macOS 27.0+** (*Golden Gate*) на **Apple Silicon** (`arm64`)
- **Xcode / Swift 5.9+** (для сборки из исходников)
- **Доступ к Универсальному доступу (Accessibility)** — запрашивается при первом запуске для чтения координат значков в строке меню

---

## Сборка и установка

Склонируйте репозиторий и запустите скрипт сборки:

```bash
git clone https://github.com/alexratbor/Slirql.git
cd Slirql
./scripts/build.sh
```

Скрипт `scripts/build.sh`:
1. Соберёт релизный бинарник (`swift build -c release`).
2. Упакует `build/Slirql.app` с `Resources/Info.plist` и канареечной иконкой `Resources/AppIcon.icns`.
3. Подпишет бандл стабильной локальной подписью (ad-hoc designated requirement).
4. Установит приложение в `/Applications/Slirql.app` и сразу запустит его.

---

## Управление

- **Левый клик по основной лапке** — открыть/скрыть значки 1-го уровня.
- **Левый клик по второй лапке** (появляется при открытом 1-м уровне) — открыть/скрыть значки 2-го уровня.
- **`⌘` + перетаскивание** — распределите любые иконки между зонами **Always Visible**, **Hidden (Tier 1)** и **Deep Hidden (Tier 2)**.
- **Правый клик по любой лапке** открывает меню настроек:
  - **Auto-Hide** (`Never`, `3s`, `5s`, `10s`, `15s`, `30s`)
  - **Icon Color** — выбор цвета пиктограммы: `System (Monochrome)` (системный адаптивный) или `Signature Canary` (фирменный канареечный градиент)
  - **Launch at Login** (`SMAppService`)
  - **Reset Zones (Show All)** — мгновенно показать все скрытые значки
  - **About Slirql** и **Quit**

---

## Архитектура

```text
Slirql/
├── Sources/
│   ├── SlirqlCore/       # ZoneManager (координаты), AXScanner, MenuBarAgentBridge
│   └── SlirqlApp/        # AppKit-интерфейс, StatusIcon (птичьи лапки), AppDelegate
├── Tests/
│   └── SlirqlCoreTests/  # Юнит-тесты классификации и пересчёта зон
├── Resources/            # Info.plist и канареечный AppIcon.icns
├── scripts/build.sh      # Релизная сборка, подпись и установка в /Applications
└── assets/               # Иллюстрации для README
```

---

## Запуск тестов

```bash
swift test
```

---

## Автор и лицензия

Автор: **Alex Ratbor**  
Лицензия: [MIT](LICENSE)
