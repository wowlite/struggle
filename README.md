# 🏮 WIRE RUSH (Roof Swing) — Roblox 2.5D Wire Runner

고군분투의 **원버튼 지붕 질주 + 와이어 스윙 손맛**과 글로벌 로블록스 흥행 공식(**스카이 플라자 로비 오라/후드 우빵 + 랭킹 동상 + 서버 2x 폭죽 + 가챠**)을 결합한 2.5D 횡스크롤 멀티플레이 와이어 러닝 게임입니다.

별도의 외부 에셋 없이 **100% 순수 Luau 코드 + 프로시저럴 3D 맵/코스메틱/이펙트**로 빌드되어, 레포지토리의 `WireRush.rbxl`을 Roblox Studio에서 열기만 하면 바로 플레이할 수 있습니다.

---

## ✨ 주요 구현 특징

### 1. 핵심 2.5D 게임플레이 & 애니메이션
- **2.5D 입체 패럴랙스 카메라** (`Camera25D.client.lua`): `+Z` 측면 고정, 속도 비례 FOV 부스트, 전방 예측 추적(Look-Ahead), 와이어 스윙 시 미세 롤 틸트, 착지/장애물 충돌 셰이크, 로비 복귀 시 기본 카메라 자동 복원.
- **원버튼 점프 & 와이어 스윙** (`WireController.client.lua`):
  - PC(`Space` / `좌클릭` / `W` / `↑`) 및 모바일(화면 전체 터치 + 우하단 원버튼 액션 링) 완벽 통합.
  - `LinearVelocity` + `AlignOrientation`으로 X축 자동 가속 질주 & Z=0 축 고정.
  - 코요테 타임 + 점프 버퍼, 지상 탭→점프, 공중 홀드→전방 45° 최적 `WireAnchor` 자동 록온 & 진자 스윙(접선 가속 + 미세 릴인), 손 떼기→전방/상단 포물선 부스트 발사!
  - `WireAction` 리모트로 다른 유저들의 화려한 와이어 스킨도 실시간 공유.
- **프로시저럴 캐릭터 애니메이션** (`CharacterAnimator.lua`): R15/R6 모두 지원 — 카운트다운 스프린터 준비 자세, 속도 비례 닌자 질주, 점프 턱(Tuck), 와이어 앵커를 향해 팔을 뻗는 동적 스윙 포즈, 와이어 해제 시 **360° 공중 앞돌기(Somersault)**, 착지 스쿼시, 장애물 비틀거림, 골인 세리머니.

### 2. 3D 배경감 & 모듈형 테마 맵
- **2개 풀 테마 내장** (`Themes.lua`, `ChunkLibrary.lua`, `TrackService.lua`):
  - 🌙 **MOONLIT ROOFTOPS (동양풍 야경 기와지붕)**: 다층 기와 처마, 금빛 치미 장식, 빛나는 창호지 창문, 처마 등불, 벚꽃 전경, 중경 가옥, 원경 다층 목탑, 거대 보름달, 흩날리는 벚꽃잎 & 풍등.
  - 🌃 **NEON CITY (사이버펑크 네온 시티)**: 네온 트림 옥상, 홀로그램 간판, 레이저 장애물, 공중 드론 와이어 앵커, 비행 차량 트래픽, 초고층 마천루 & 신스웨이브 네온 링.
- **모듈형 청크 조합**: `Hops`, `LongRun`, `WireGap`, `WireChain`, `CoinArch`, `Steps`, `DropWire` 7종 패턴으로 매 판 약 1,500m 코스를 생성하며, `ReplicatedStorage.MapChunks`에 직접 만든 프리팹 모델도 섞어서 사용할 수 있습니다.

### 3. 고퀄리티 UI & 3D 프리뷰 쇼케이스
- **레이스 HUD** (`HUDController.client.lua`): 실시간 트랙 진행도 바(유저 핀 이동), Top 3 스트립, 추월 시 펀치 애니메이션이 터지는 순위 메달, 불타는 콤보 게이지(`x10 ON FIRE`, `x25 FEVER`), 속도계 & 사이드 스피드라인 비네트, 3D 월드 좌표에서 튀어 오르는 `+1` / `COMBO +5!` 팝업, 임팩트 `3-2-1-GO!`, 7초 즉시 부활 모달, 관전 바, 골드 선버스트 결과 포디움.
- **상점 / 옷장 / 가챠** (`MenuController.client.lua`): 모든 코스메틱과 상자를 **실시간 회전하는 3D `ViewportFrame`**으로 미리 볼 수 있으며, 가챠 오픈 시 상자 흔들림 → 희귀도 광선 폭발 → 3D 아이템 공개 연출이 재생됩니다.

### 4. 화려한 과금/수집 스킨 이펙트 & 로비 우빵(Flex)
- **스카이 플라자 로비** (`LobbyBuilder.lua`, `LeaderboardStatues.server.lua`): 부유석 광장, 도리이, 벚꽃나무, **명예의 전당(최다 우승 1위 & 최다 후원 1위 실시간 아바타 동상 + Top 10 보드)**, 가챠 신사, 상점, 옷장 거울, 서버 부스트 폭죽 발사대.
- **25종 프로시저럴 코스메틱** (`CosmeticsData.lua`, `CosmeticBuilder.lua`):
  - **와이어 스킨 (8종)**: Hemp Rope, Crimson Silk, Jade Spirit, Neon Pulse, Thunder Chain(번개 3중 아크), Dragon Fire(불꽃 파티클), Galaxy Strand(무지개 2중 코어 + 별), Golden Emperor(VIP 전용).
  - **트레일 (6종)**: Wind Streak, Ember Tail, Sakura Drift, Neon Streak, Prism Rush, Void Rift.
  - **로비 오라 (6종)**: Static Spark, Sakura Storm, Inferno, Thunder God, Golden Halo(회전 황금 광륜), Celestial Dragon(3중 궤도 리본 + 무지개 광원).
  - **후드/마스크 (5종)**: Runner Headband, Shadow Ninja Hood, Kitsune Mask(여우불), Cyberpunk Hood(네온 바이저), Oni Warlord Crown(황금 왕관 + 화염).
- **수익화 & 데이터 저장** (`Monetization.server.lua`, `DataService.lua`):
  - 영구 패스: `2x Coins`, `Coin Magnet`, `VIP` (황금 칭호 + 매 판 보너스 + Golden Emperor 와이어).
  - 개발자 상품: `Instant Revive` (판당 1회 즉시 부활), `Server 2x Coins (10분)` (전원 2배 + 글로벌 배너 + 광장 폭죽쇼), 코인 팩, `Dragon Crate`.
  - Studio 테스트 모드(`Config.TestPurchasesInStudio = true`): ID가 `0`인 상태에서도 스튜디오 안에서 모든 과금/부활/폭죽/드래곤 상자를 무료로 바로 테스트할 수 있습니다.

---

## 🚀 실행 방법 (Roblox Studio)

### 방법 1: 빌드된 `.rbxl` 바로 열기 (가장 빠름)
1. 이 레포지토리의 [`WireRush.rbxl`](./WireRush.rbxl)을 다운로드합니다.
2. **Roblox Studio**에서 `WireRush.rbxl`을 열고 **Play (F5)**를 누르세요!
3. 데이터 저장(DataStore)을 테스트하려면 `Game Settings → Security → Enable Studio Access to API Services`를 켜세요.

### 방법 2: Rojo로 실시간 동기화 개발
```bash
# Rojo 7.x 설치 후 프로젝트 루트에서 실행
rojo serve default.project.json
# 또는 새 .rbxl 빌드
rojo build -o WireRush.rbxl
```
Roblox Studio에서 Rojo 플러그인으로 `localhost:34872`에 연결하면 소스 파일 수정이 실시간 반영됩니다.

### 배포 전 체크리스트
- [`src/ReplicatedStorage/Modules/Config.lua`](./src/ReplicatedStorage/Modules/Config.lua)의 `Config.GamePasses`와 `Config.Products`에 Creator Dashboard에서 발급한 실제 `Id`를 입력하세요.
- 직접 맵 청크를 커스텀하고 싶다면 Studio 커맨드 바에서 아래 명령을 실행해 `ReplicatedStorage.MapChunks`로 샘플 청크를 추출할 수 있습니다:
  ```lua
  require(game.ServerScriptService.Services.ChunkLibrary).BakeAll()
  ```

---

## 📁 프로젝트 구조

```text
default.project.json
WireRush.rbxl
src/
 ├── ReplicatedStorage/Modules/
 │    ├── Config.lua            # 이동/와이어/카메라/매치/보상/과금 설정
 │    ├── Themes.lua            # 동양풍 야경 / 사이버펑크 네온 / 로비 테마
 │    ├── CosmeticsData.lua     # 와이어/트레일/오라/후드 카탈로그 & 가챠 확률표
 │    ├── CosmeticBuilder.lua   # 프로시저럴 3D 코스메틱 & 애니메이션 와이어 빌더
 │    ├── UIKit.lua             # 글로시 3D UI 툴킷 (그라데이션/샤인/선버스트/오토스케일)
 │    └── ClientBus.lua         # 클라이언트 내부 이벤트 버스
 ├── ServerScriptService/
 │    ├── Services/
 │    │    ├── DataService.lua  # DataStoreService 프로필/순위표/멀티플라이어
 │    │    ├── ChunkLibrary.lua # 테마별 지붕 청크 7종 + 3D 패럴랙스 배경 생성기
 │    │    ├── TrackService.lua # 트랙 조립, 코인 배치, 부활 세이프스팟 계산
 │    │    └── LobbyBuilder.lua # 부유 스카이 플라자 로비 프로시저럴 빌더
 │    ├── MatchManager.server.lua        # 로비 ↔ 카운트다운 ↔ 레이스 ↔ 결과 루프
 │    ├── CosmeticsManager.server.lua    # 캐릭터 코스메틱/VIP 칭호 적용 & 가챠 처리
 │    ├── Monetization.server.lua        # 게임패스 / 개발자 상품 / ProcessReceipt
 │    └── LeaderboardStatues.server.lua  # 명예의 전당 1위 아바타 동상 & Top 10 보드
 └── StarterPlayer/StarterPlayerScripts/
      ├── Camera25D.client.lua           # 2.5D 측면 카메라 + FOV + 셰이크
      ├── CharacterAnimator.lua          # R15/R6 프로시저럴 질주/스윙/360° 플립 애니메이터
      ├── WireController.client.lua      # 자동 질주, Z축 고정, 원버튼 점프 & 와이어 물리
      ├── EffectsController.client.lua   # 테마 라이팅, 보름달, 3D 코인 자석, 오라/폭죽 VFX
      ├── HUDController.client.lua       # 레이스/로비 HUD, 콤보, 부활, 관전, 결과 포디움
      └── MenuController.client.lua      # 3D ViewportFrame 쇼케이스 상점/옷장/가챠 UI
```
