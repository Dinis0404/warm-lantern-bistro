# 《暖燈雙人小館》開發規劃文檔（Development Plan）

> **對應企劃**：[GAME_DESIGN_PLAN.md](./GAME_DESIGN_PLAN.md)  
> **文件目的**：定義技術架構、資料結構、模組接口、聯機協定、存檔格式、Git 備份規範與 M1～M5 工程任務清單。

---

## 一、 技術架構總覽

### 1.1 推薦技術棧（桌面版優先）
* **主引擎**：**Godot 4.x（GDScript）** — 免費開源、輕量、3D 渲染與 UI 開發快，打包 Windows/macOS 簡單。
  * *備選方案*：若改選 **Tauri + Three.js**，下列的 `data/*.json`、事件匯流排、存檔結構與聯機封包格式皆可直接沿用。
* **聯機架構**：**房主權威（Host-Authoritative）**
  * 透過 `NetworkAdapter` 抽象層隔離底層傳輸，開發期用 `ENet`（本機／區域網直連），正式版無痛切換成 **Steam P2P（GodotSteam）** 或 **輕量 WebSocket/WebRTC 信令中繼**。
* **資料與存檔**：純 JSON 資料驅動（方便後續擴充與版控 diff）。

### 1.2 系統分層圖

```text
┌──────────────────────────────────────────────────────────┐
│  UI / HUD 層（店鋪、圖鑑、靈感卡、裝修工具列、雙視角指示）  │
├──────────────────────────────────────────────────────────┤
│  表現層（3D 場景、角色動畫、料理模型、粒子、日夜燈光、音效） │
├──────────────────────────────────────────────────────────┤
│  核心邏輯層（GameState / Cooking / Customer / Layout / Day）│
├──────────────────────────────────────────────────────────┤
│  基礎設施層（EventBus / DataRegistry / SaveManager / Net） │
└──────────────────────────────────────────────────────────┘
```

---

## 二、 建議專案目錄結構

```text
Leisure/
├─ GAME_DESIGN_PLAN.md          # 遊戲企劃書
├─ DEVELOPMENT_PLAN.md          # 本開發規劃文檔
├─ project/                     #（M1 建立）主遊戲專案根目錄
│  ├─ data/                     # 資料驅動設定表（JSON，擴充只需改這裡）
│  │  ├─ ingredients.json       # 食材定義
│  │  ├─ recipes.json           # 食譜與客製標籤
│  │  ├─ stations.json          # 設備、家具、裝飾品屬性
│  │  ├─ perks.json             # 正向靈感卡
│  │  ├─ customers.json         # 一般客人與熟客設定
│  │  └─ expansions.json        # 店面擴建與牆地主題
│  ├─ scenes/                   # 3D 場景與 UI 預製體
│  ├─ scripts/
│  │  ├─ core/
│  │  │  ├─ event_bus.gd        # 全域事件匯流排（擴充接口）
│  │  │  ├─ data_registry.gd    # JSON 載入與驗證
│  │  │  ├─ game_state.gd       # 經濟、天數、解鎖狀態
│  │  │  └─ save_manager.gd     # 自動存檔、讀檔與版本遷移
│  │  ├─ gameplay/
│  │  │  ├─ day_cycle.gd        # 悠閒日夜制（備貨／開店／打烊）
│  │  │  ├─ grid_layout.gd      # 網格管理、擺設、旋轉、阻擋檢查
│  │  │  ├─ cooking_system.gd   # 烹飪狀態機（無燒焦保溫）
│  │  │  ├─ customer_ai.gd      # 無壓力入座、點單、喜好判定、離開
│  │  │  └─ camera_rig.gd       # 雙視角切換（俯視縮放旋轉 ↔ 第三人稱）
│  │  └─ net/
│  │     ├─ network_adapter.gd  # 聯機抽象介面
│  │     ├─ enet_adapter.gd     # 本機／區域網實作
│  │     └─ relay_adapter.gd    #（預留）Steam P2P / 雲端中繼實作
│  └─ assets/                   # 模型、材質、字型、音效、BGM
└─ docs/                        #（預留）美術規範、平衡表、測試紀錄
```

---

## 三、 核心資料結構（JSON Schema 範例）

### 3.1 `data/recipes.json`
```json
{
  "ramen_shoyu": {
    "id": "ramen_shoyu",
    "name": "醬油拉麵",
    "category": "ramen",
    "base_ingredients": ["noodle_cooked", "broth_shoyu", "chashu"],
    "optional_tags": ["add_egg", "no_scallion"],
    "price": 120,
    "hearts": 3,
    "unlocked_by_default": true
  }
}
```

### 3.2 `data/stations.json`
```json
{
  "noodle_boiler": {
    "id": "noodle_boiler",
    "name": "煮麵鍋",
    "category": "kitchen",
    "size": [1, 1],
    "price": 200,
    "cozy_bonus": 0,
    "interact_mode": "auto_cook",
    "burnable": false
  }
}
```

### 3.3 自動存檔格式（`user://saves/save_slot_01.json`）
```json
{
  "version": 1,
  "saved_at": "2026-12-30T16:15:00+08:00",
  "shop_name": "暖燈雙人小館",
  "day": 1,
  "coins": 300,
  "hearts": 0,
  "total_served": 0,
  "unlocked_recipes": ["ramen_shoyu", "onigiri_salmon", "matcha"],
  "recipe_mastery": {},
  "taken_perks": [],
  "layout": {
    "placed": [
      { "uid": "st_001", "type": "counter", "gx": 3, "gz": 2, "rot": 0 }
    ],
    "warehouse": []
  },
  "customization": {
    "floor_theme": "warm_oak",
    "wall_theme": "cream_wood",
    "curtain_style": "indigo_classic"
  },
  "guests_met": {},
  "extensions": {}
}
```
* **自動存檔觸發時機**：
  1. 每次手動「打烊結算」完成後
  2. 每次購買／移動／收納家具完成後
  3. 營業中每 60 秒靜默存檔（寫入暫存檔再原子替換，避免當機壞檔）

---

## 四、 核心模組與狀態機設計

### 4.1 悠閒日夜狀態機（`day_cycle.gd`）
```text
PREP（白天備貨／裝修，無客人）
   ── 房主點「掛出暖簾・開店」 ──► OPEN（迎客營業，光影由日轉黃昏再轉暖夜）
   ── 房主點「休息打烊」 ──────► CLOSING（不再進新客，等現有客人吃完）
   ── 場上所有客人離開 ────────► SUMMARY（當日暖心結算 + 靈感卡 + 自動存檔）
   ── 關閉結算畫面 ────────────► PREP（day + 1）
```

### 4.2 設備烹飪狀態機（零燒焦保證）
`EMPTY` → `PROCESSING`（切／煮／烤／泡，進度可中斷保留） → `READY_WARM`（金黃完成＋暖光／叮咚提醒，**永久保溫不會燒焦**） → 被取走回到 `EMPTY`。

### 4.3 網格裝修驗證規則（`grid_layout.gd`）
* 家具不可超出目前解鎖的房間邊界。
* 家具不可與其他已放置家具重疊。
* 每次擺放後執行簡易 **BFS 連通性檢查**：確保「大門口 → 每張餐桌」與「廚房主要區域」至少留有一條可通行路徑（若擋住會顯示友善黃／紅框提示，不直接崩潰或卡死）。

### 4.4 雙視角控制器（`camera_rig.gd`）
| 模式 | 操作方式 | 自動行為 |
| :--- | :--- | :--- |
| **俯視模式（Overview）** | 右鍵拖曳旋轉、滾輪縮放、WASD 平移／跟隨 | 進入「裝修模式」時自動柔和切換至此 |
| **第三人稱模式（Follow）** | 跟隨本地玩家斜後方，滑鼠微調角度 | 切換 `V` 鍵可與俯視模式平滑過渡 |

---

## 五、 擴充接口（`EventBus` & `NetworkAdapter`）

### 5.1 `EventBus` 事件列表
為了方便後續隨時加「成就、節日活動、熟客劇情、動態 BGM」，所有核心動作都廣播事件：
* `day_phase_changed(new_phase, day_num)`
* `order_served(customer_id, recipe_id, matched_prefs, tips)`
* `recipe_unlocked(recipe_id)`
* `furniture_changed(action, station_data)`
* `perk_selected(perk_id)`
* `player_emoted(player_id, emote_id)`
* `save_completed(slot_id)`

### 5.2 `NetworkAdapter` 同步封包規範
* **房主權威（Host-Authoritative）**：
  * `player_state`（20Hz）：`{ id, x, z, rot, anim, held_item }`
  * `action_request`（即時）：`{ id, type: "interact" | "emote" | "place_furniture" | "buy" }`
  * `world_snapshot`（10～15Hz）：`{ phase, stations[], customers[], coins, hearts }`
  * `layout_full_sync`（變更時）：完整家具陣列與倉庫清單
* **防錯策略**：客戶端對移動做線性插值（Lerp）；重要經濟與解鎖狀態一律以房主回傳為準，避免雙邊金幣或家具不同步。

---

## 六、 開發里程碑與驗收標準（M1～M5）

| 階段 | 任務內容 | 驗收標準 | Git 里程碑標籤 |
| :--- | :--- | :--- | :--- |
| **M1 骨架與雙視角** | 建立專案結構、`EventBus`、`DataRegistry`、基礎木屋 3D 網格、雙人角色與 `camera_rig` 雙視角切換 | 兩人可於場景內順暢散步，按 `V` 平滑切換俯視／第三人稱，並可載入 JSON | `v0.1-skeleton` |
| **M2 核心烹飪循環** | 實作 `cooking_system`（無燒焦保溫）、拉麵＋飯糰＋抹茶流程、客製喜好加分、無壓力 `customer_ai` | 完整走完「取料→備料→煮製→組裝→上菜→收碗→領金幣愛心」閉環 | `v0.2-cooking` |
| **M3 日夜制與裝修** | `day_cycle`（開店／打烊／結算光影）、`grid_layout`（移動／旋轉／倉庫／BFS 防堵檢查）、商店購買 | 可隨時擺放家具且不擋死客人，開店到打烊完整流轉 | `v0.3-layout-day` |
| **M4 存檔與成長** | `save_manager` 自動存檔與版本欄位、靈感卡二選一、食譜熟練度與熟客圖鑑 UI | 重開遊戲後金幣、裝修、已解鎖菜單與熟客紀錄 100% 還原 | `v0.4-save-growth` |
| **M5 聯機與打磨** | `ENet` 雙人聯機實測（預留 Steam/Relay 切換層）、雙人合奏 Bonus、表情、柔和音效與 Lo-Fi BGM | 兩台裝置／雙開穩定同步無漂移，體驗療癒流暢 | `v0.5-coop-polish` |

---

## 七、 Git 備份與版本管理規範

1. **分支策略**：
   * `main` / `master`：永遠保持「可執行／文件完整」的穩定狀態。
   * 功能分支：`feat/m1-camera`、`feat/m2-cooking` 等，完成驗證後合併回主分支。
2. **提交頻率與訊息規範**：
   * 每完成一個小功能或階段性修改就立刻 `commit` 備份。
   * 格式：`<type>: <簡短說明>`（例如 `docs:`、`feat:`、`fix:`、`refactor:`、`asset:`）。
3. **里程碑標籤（Tag）**：每個 M1～M5 驗收通過後打上對應 tag（如 `v0.1-skeleton`），隨時可回溯。
4. **`.gitignore`**：進入 M1 建立專案後立即加入 `.gitignore`，排除暫存快取、匯出執行檔與本地測試存檔（保留 `data/*.json` 設定表）。
5. **遠端備份**：連結 GitHub 倉庫後，每次重大提交同步 `git push` 至遠端。

---

## 八、 風險與避坑備忘

* **模型與美術負荷**：M1～M2 先使用乾淨的色塊／低多邊形占位模型跑通手感，確認好玩再逐一替換精修模型。
* **聯機擋路／雙人同時拿同一樣東西**：互動請求統一交由房主依先後順序原子處理（誰先到誰拿到），避免物品複製或消失。
* **存檔版本不相容**：所有存檔強制帶 `version` 欄位與 `extensions: {}` 預留區，未來新增欄位時若舊檔缺少就自動填預設值。
