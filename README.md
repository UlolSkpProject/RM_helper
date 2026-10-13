# SeoulSpace RM Helper

SketchUp 확장 프로그램 — 공간 분류 기반 재질(Material) 일괄 생성 및 Face 페인팅 도구

![SeoulSpace RM Helper 실행 화면](docs/images/preview.png)

---

## 개요

`SeoulSpace RM Helper`는 공공기관·지하철 등 시설 유형별로 정의된 공간 분류 색상표(data/*.json)를 기반으로 SketchUp 재질을 자동 생성하고, 선택한 Face에 즉시 적용할 수 있는 확장 프로그램입니다.

---

## 기능

- **그룹 탭 전환** — 공공기관 / 지하철 등 시설 유형별 색상표 전환
- **패치 그리드 UI** — 공간명·색상을 카드 형태로 한눈에 확인
- **재질 일괄 생성** — 현재 그룹의 모든 재질을 SketchUp Materials에 한 번에 등록
- **단일 재질 적용** — 패치 선택 후 적용하기 버튼(또는 더블클릭)으로 선택 Face에 즉시 페인팅
- **앞면 / 뒷면 개별 재질** — `frontface` / `backface` 이중 재질 지원 (창문 등)
- **공간명·재질명 검색** — 실시간 필터링
- **정렬** — 기본 / 오름차순 / 내림차순

---

## 설치

### 방법 1 — 파일 직접 복사 (개발·테스트용)
1. SketchUp Plugins 폴더에 아래 두 항목을 그대로 복사합니다.
```
%APPDATA%\SketchUp\SketchUp 2026\SketchUp\Plugins\
├── rm_helper.rb
└── rm_helper\
```
2. 이후 SketchUp을 재시작하면 확장이 자동으로 로드됩니다.

### 방법 2 — rbz 설치 (배포용)

1. [Releases](https://github.com/UlolSkpProject/RM_helper/releases/tag/v1.0.0) 페이지에서 `rm_helper.rbz` 다운로드
2. SketchUp → 확장 프로그램 관리자 → 확장 프로그램 설치 → .rbz 선택
3. SketchUp 재시작

---

## 사용법

1. SketchUp 모델에서 재질을 적용할 Face 또는 Group/Component 선택
2. **확장 프로그램 → SeoulSpace Plugins → Tag 기반 재질 적용** 실행
3. 상단 탭에서 시설 유형(공공기관 / 지하철 등) 선택
4. 원하는 공간 패치 클릭 → **적용하기** (또는 패치 더블클릭)
5. 선택 객체의 모든 Face에 해당 재질이 적용됨

> **재질 일괄 생성**: `재질 일괄 생성` 버튼을 누르면 현재 그룹의 전체 재질이 SketchUp Materials 패널에 등록됩니다. 수동 페인트 작업 전 먼저 실행하면 편리합니다.

---

## 색상 데이터 구조

색상표는 `rm_helper/data/` 디렉토리의 JSON 파일로 관리됩니다.

```
rm_helper/data/
├── 공공기관.json
├── 지하철.json
└── (추가 시설 유형).json
```

### JSON 스키마

```json
{
  "name": "지하철",
  "code": "SUB",
  "entries": [
    {
      "name": "출입구",
      "code": "Entrance",
      "frontface": {
        "rgb": [50, 205, 50],
        "material": "0069_라임녹색"
      }
    },
    {
      "name": "창문",
      "code": "Window",
      "frontface": {
        "rgb": [218, 112, 214],
        "material": "0120_연보라"
      },
      "backface": {
        "rgb": [255, 228, 196],
        "material": "0012_비스크색"
      }
    }
  ]
}
```

| 필드 | 필수 | 설명 |
|------|------|------|
| 최상위 `name` | ✅ | 시설 유형명 (UI에 표시) |
| 최상위 `code` | ✅ | 재질명에 사용하는 대문자 시설 유형 코드 (`PUB`, `SUB`) |
| `entries[].name` | ✅ | 공간명 (UI에 표시) |
| `entries[].code` | ✅ | 재질명에 사용하는 영문 UpperCamelCase 공간 코드 |
| `frontface.rgb` | ✅ | 앞면 색상 `[R, G, B]` |
| `frontface.material` | ✅ | 원본 색상 식별명 (빈 문자열 또는 `기본재질`이면 기본 배경색) |
| `backface` | ❌ | 뒷면 재질 (창문 등 투명 Face에 활용) |

SketchUp에 생성되는 재질명은 JSON의 시설 유형 코드와 공간 코드를 이용해
`RM_{시설유형 code}_{공간 code}` 형식으로 지정됩니다. 예: `RM_PUB_FirstAidRoom`.
앞면과 뒷면 재질이 모두 필요한 항목은 색상을 구분하기 위해 소문자 `_front`, `_back`
접미사를 사용합니다. 예: `RM_SUB_Window_front`, `RM_SUB_Window_back`.

새 시설 유형을 추가하려면 동일한 스키마의 JSON 파일을 `data/` 디렉토리에 추가하기만 하면 됩니다.

### JSON 포맷팅

`rgb` 숫자 배열은 한 줄로 유지하는 전용 formatter를 제공합니다.

```sh
ruby tools/format_json.rb
ruby tools/format_json.rb --check
```

---

## 파일 구조

```
rm_helper.rb                  ← 확장 등록 (loader)
rm_helper/
├── core.rb                   ← 진입점, 메뉴 등록
├── material_catalog.rb       ← JSON 파싱, 색상표 도메인 모델
├── material_service.rb       ← 재질 생성 / Face 페인팅 로직
├── ui/
│   ├── tag_palette_dialog.rb  ← UI::HtmlDialog 동작
│   └── tag_palette_dialog.html ← 대화상자 화면
└── data/
    ├── 공공기관.json
    └── 지하철.json
```

---

## 개발 환경

- SketchUp 2026 (Ruby 3.x)
- Windows 10/11
- `UI::HtmlDialog` 기반 (CEF)

---

## 라이선스

MIT License — 자세한 내용은 [LICENSE](LICENSE) 참조
