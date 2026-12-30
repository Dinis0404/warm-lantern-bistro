# 暖燈雙人小館（Warm Lantern Bistro 3D）

一款 **零壓力、慢慢玩、耐玩有深度** 的 **Godot 4 3D 雙人休閒日式拉麵與居酒屋經營遊戲**。

## 文件索引
* 遊戲企劃書：[GAME_DESIGN_PLAN.md](./GAME_DESIGN_PLAN.md)
* 工程開發規劃：[DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md)

## 如何開啟專案（Godot 4.3+）
1. 至 [Godot 官網](https://godotengine.org/download/) 下載 **Godot 4.3+ Standard Edition**（免安裝，解壓縮即可執行）。
2. 打開 Godot Project Manager，點選 **Import**，選擇 `project/project.godot`。
3. 進入編輯器後按右上角 **▶️（F5）** 即可執行！

## 目前里程碑（M1：`v0.1-skeleton`）
* 完整資料驅動 JSON（`project/data/*.json`）
* `EventBus`、`DataRegistry`、`GameState`、`SaveManager`（含自動存檔與版本欄位）
* `NetworkAdapter` 聯機抽象接口
* 溫馨日式木屋 3D 場景（暖簾、格子窗、和紙燈籠、初始家具布局）
* 雙人角色散步（P1 `WASD` + `Q` 比心 / P2 `方向鍵`）
* 雙視角平滑切換（按 `V` 切換 **自由旋轉縮放俯視 3D** ↔ **第三人稱跟隨**，右鍵旋轉、滾輪縮放）
