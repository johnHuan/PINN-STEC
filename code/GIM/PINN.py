import torch
import torch.nn as nn
import torch.optim as optim
from torch.utils.data import Dataset, DataLoader
import pandas as pd
import numpy as np
import os
import warnings
from sklearn.metrics import r2_score, mean_squared_error, mean_absolute_error
import matplotlib.pyplot as plt

warnings.filterwarnings("ignore")

# ==============================================================================
# 0. 全局配置区
# ==============================================================================
device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
print(f"🔥 当前计算设备: {device} | 运行模式: ⚡6测站读取 5 维参数并自动预测⚡")

STATIONS = ["ABPO", "GANP", "KRGG", "MAR7", "NKLG", "WUH2"]
BASE_DIR = r"D:\study\tec\修改意见\解算STEC\result\Final_By_Station"
OUTPUT_DIR = (
    r"D:\study\tec\修改意见\解算STEC\result\Model_Outputs\pinn_dnn_full\注意力\贝叶斯"
)

EPOCHS = 100
FORECAST_STEPS_LIST = [10, 30, 60, 120]
R_E, H_M = 6371.0, 350.0

PARAMS_CSV = os.path.join(OUTPUT_DIR, "Best_Hyperparameters_5D.csv")
if not os.path.exists(PARAMS_CSV):
    raise FileNotFoundError(f"❌ 找不到参数文件 {PARAMS_CSV}，请先运行脚本一！")
df_params = pd.read_csv(PARAMS_CSV)

for STATION_NAME in STATIONS:
    print(f"\n=====================================================================")
    print(f"🔄 正在处理测站: {STATION_NAME}")

    # 🌟 提取当前测站的专属 5 维参数
    station_params = df_params[df_params["Station"] == STATION_NAME].iloc[0]
    LEARNING_RATE = float(station_params["lr"])
    LAMBDA_NONNEG = float(station_params["lam_nonneg"])
    LAMBDA_MAP = float(station_params["lam_map"])
    HIDDEN_DIM = int(station_params["hidden_dim"])
    BATCH_SIZE = int(station_params["batch_size"])

    print(
        f"📋 载入参数 -> lr: {LEARNING_RATE:.5f} | nonneg: {LAMBDA_NONNEG:.5f} | map: {LAMBDA_MAP:.5f} | hidden_dim: {HIDDEN_DIM} | batch_size: {BATCH_SIZE}"
    )
    print(f"=====================================================================")

    STATION_CSV = os.path.join(BASE_DIR, f"{STATION_NAME}_Final_31Days_Weather.csv")

    df = pd.read_csv(STATION_CSV)
    df["Full_DateTime"] = pd.to_datetime(df["Date"] + " " + df["Time"])

    hr_float = (
        df["Full_DateTime"].dt.hour
        + df["Full_DateTime"].dt.minute / 60.0
        + df["Full_DateTime"].dt.second / 3600.0
    )
    df["HRS"] = np.sin(2 * np.pi * hr_float / 24.0)
    df["HRC"] = np.cos(2 * np.pi * hr_float / 24.0)

    df = df.sort_values(["Sat", "Full_DateTime"]).reset_index(drop=True)
    df["STEC_Diff_5m"] = (
        df.groupby("Sat")["STEC_GIM"].diff(10).fillna(0.0).clip(-15, 15)
    )
    df["STEC_Diff_15m"] = (
        df.groupby("Sat")["STEC_GIM"].diff(30).fillna(0.0).clip(-30, 30)
    )
    df["STEC_Diff_30m"] = (
        df.groupby("Sat")["STEC_GIM"].diff(60).fillna(0.0).clip(-50, 50)
    )

    weather_cols = [
        "STEC_GIM",
        "Elevation",
        "Azimuth",
        "IPP_Lat",
        "IPP_Lon",
        "VTEC_GIM",
        "Bz_GSM_nT",
        "Vsw_km_s",
        "Pdyn_nPa",
        "Kp",
        "Dst_nT",
        "F10.7",
        "AE_nT",
        "STEC_Diff_5m",
        "STEC_Diff_15m",
        "STEC_Diff_30m",
    ]
    feature_cols = ["HRS", "HRC"] + weather_cols

    target_cols, el_fut_cols, vtec_fut_cols = [], [], []
    for step in FORECAST_STEPS_LIST:
        t_col, time_col = f"True_STEC_{step}steps", f"Time_{step}steps"
        e_col, v_col = f"Fut_El_{step}steps", f"Fut_VTEC_{step}steps"

        df[t_col] = df.groupby("Sat")["STEC_GIM"].shift(-step)
        df[e_col] = df.groupby("Sat")["Elevation"].shift(-step)
        df[v_col] = df.groupby("Sat")["VTEC_GIM"].shift(-step)
        df[time_col] = df.groupby("Sat")["Full_DateTime"].shift(-step)

        invalid_mask = (df[time_col] - df["Full_DateTime"]) != pd.Timedelta(
            seconds=step * 30
        )
        df.loc[invalid_mask, [t_col, e_col, v_col, time_col]] = np.nan

        target_cols.append(t_col)
        el_fut_cols.append(e_col)
        vtec_fut_cols.append(v_col)

    sorted_times = df["Full_DateTime"].sort_values().values
    threshold_time = sorted_times[int(len(sorted_times) * 0.70)]
    train_mask = df["Full_DateTime"] <= threshold_time

    weather_mean = df.loc[train_mask, weather_cols].mean().values
    weather_std = df.loc[train_mask, weather_cols].std().values + 1e-8

    X_weather_norm = (df[weather_cols].values - weather_mean) / weather_std
    X_norm_list = []
    w_idx = 0
    for col in feature_cols:
        if col in ["HRS", "HRC"]:
            X_norm_list.append(df[col].values.reshape(-1, 1))
        else:
            X_norm_list.append(X_weather_norm[:, w_idx].reshape(-1, 1))
            w_idx += 1
    X_norm = np.concatenate(X_norm_list, axis=1).astype(np.float32)

    stec_mean = weather_mean[weather_cols.index("STEC_GIM")]
    stec_std = weather_std[weather_cols.index("STEC_GIM")]

    class PointPINNDataset(Dataset):
        def __init__(self, X, Y, el_fut, vtec_fut):
            self.X, self.Y = torch.tensor(X, dtype=torch.float32), torch.tensor(
                Y, dtype=torch.float32
            )
            self.el_fut, self.vtec_fut = torch.tensor(
                el_fut, dtype=torch.float32
            ), torch.tensor(vtec_fut, dtype=torch.float32)

        def __len__(self):
            return len(self.X)

        def __getitem__(self, idx):
            return self.X[idx], self.Y[idx], self.el_fut[idx], self.vtec_fut[idx]

    global_time_sort_idx = np.argsort(df["Full_DateTime"].values)
    train_end = int(len(df) * 0.70)
    val_end = int(len(df) * 0.85)

    train_idx, val_idx, test_idx = (
        global_time_sort_idx[:train_end],
        global_time_sort_idx[train_end:val_end],
        global_time_sort_idx[val_end:],
    )

    Y_all, El_all, VTEC_all = (
        df[target_cols].values.astype(np.float32),
        df[el_fut_cols].values.astype(np.float32),
        df[vtec_fut_cols].values.astype(np.float32),
    )

    # 使用读取到的 BATCH_SIZE
    train_loader = DataLoader(
        PointPINNDataset(
            X_norm[train_idx], Y_all[train_idx], El_all[train_idx], VTEC_all[train_idx]
        ),
        batch_size=BATCH_SIZE,
        shuffle=True,
    )
    val_loader = DataLoader(
        PointPINNDataset(
            X_norm[val_idx], Y_all[val_idx], El_all[val_idx], VTEC_all[val_idx]
        ),
        batch_size=BATCH_SIZE,
        shuffle=False,
    )
    all_loader = DataLoader(
        PointPINNDataset(X_norm, Y_all, El_all, VTEC_all),
        batch_size=BATCH_SIZE,
        shuffle=False,
    )

    #  动态网络架构 (使用读取到的 HIDDEN_DIM)
    class PINN_DNN(nn.Module):
        def __init__(self, input_dim, output_dim, stec_mean, stec_std, hidden_dim):
            super(PINN_DNN, self).__init__()
            self.stec_mean, self.stec_std = stec_mean, stec_std
            self.feature_attention = nn.Sequential(
                nn.Linear(input_dim, input_dim), nn.Sigmoid()
            )
            self.net = nn.Sequential(
                nn.Linear(input_dim, hidden_dim),
                nn.GELU(),
                nn.Linear(hidden_dim, hidden_dim),
                nn.GELU(),
                nn.Linear(hidden_dim, hidden_dim // 2),
                nn.GELU(),
                nn.Linear(hidden_dim // 2, hidden_dim // 4),
                nn.GELU(),
                nn.Linear(hidden_dim // 4, output_dim),
            )

        def forward(self, x):
            attn_weights = self.feature_attention(x)
            residual_raw = self.net(x * attn_weights) * self.stec_std
            current_stec_raw = x[:, 2:3] * self.stec_std + self.stec_mean
            return current_stec_raw + residual_raw

    model = PINN_DNN(
        len(feature_cols), len(FORECAST_STEPS_LIST), stec_mean, stec_std, HIDDEN_DIM
    ).to(device)
    optimizer = optim.Adam(model.parameters(), lr=LEARNING_RATE, weight_decay=1e-4)

    best_val_rmse = float("inf")
    model_save_path = os.path.join(OUTPUT_DIR, f"PINN_DNN_{STATION_NAME}.pth")
    history_train_loss, history_val_rmse = [], []

    for epoch in range(EPOCHS):
        model.train()
        total_loss = 0.0
        for batch_X, batch_Y, batch_el_fut, batch_vtec_fut in train_loader:
            batch_X, batch_Y = batch_X.to(device), batch_Y.to(device)
            batch_el_fut, batch_vtec_fut = batch_el_fut.to(device), batch_vtec_fut.to(
                device
            )
            optimizer.zero_grad()
            stec_pred = model(batch_X)

            data_mask = ~torch.isnan(batch_Y)
            if data_mask.any():
                y_pred = stec_pred[data_mask]
                y_true = batch_Y[data_mask]
                weight = 1.0 + (y_true / (model.stec_mean + 1e-8)) ** 2
                loss_data = torch.mean(weight * ((y_pred - y_true) ** 2))
            else:
                loss_data = 0.0

            loss_non_neg = torch.mean(torch.relu(-stec_pred))

            map_mask = ~torch.isnan(batch_el_fut) & ~torch.isnan(batch_vtec_fut)
            if map_mask.any():
                el_fut_rad = batch_el_fut[map_mask] * (np.pi / 180.0)
                ratio = (R_E * torch.cos(el_fut_rad)) / (R_E + H_M)
                vtec_pred_mapped = stec_pred[map_mask] / (
                    1.0 / torch.cos(torch.asin(ratio))
                )
                loss_mapping = torch.mean(
                    (vtec_pred_mapped - batch_vtec_fut[map_mask]) ** 2
                )
            else:
                loss_mapping = 0.0

            loss_total = (
                loss_data + LAMBDA_NONNEG * loss_non_neg + LAMBDA_MAP * loss_mapping
            )
            loss_total.backward()
            optimizer.step()
            total_loss += loss_total.item()

        model.eval()
        val_preds, val_truths = [], []
        with torch.no_grad():
            for v_X, v_Y, _, _ in val_loader:
                val_preds.append(model(v_X.to(device)).cpu().numpy())
                val_truths.append(v_Y.numpy())
        val_preds = np.vstack(val_preds)
        val_truths = np.vstack(val_truths)

        v_mask = ~np.isnan(val_truths)
        v_rmse = np.sqrt(mean_squared_error(val_truths[v_mask], val_preds[v_mask]))
        v_r2 = r2_score(val_truths[v_mask], val_preds[v_mask])

        avg_train_loss = total_loss / len(train_loader)
        history_train_loss.append(avg_train_loss)
        history_val_rmse.append(v_rmse)

        if v_rmse < best_val_rmse:
            best_val_rmse = v_rmse
            torch.save(model.state_dict(), model_save_path)

        if (epoch + 1) % 10 == 0 or epoch == 0:
            print(
                f"Epoch [{epoch+1:02d}/{EPOCHS}] | Train Loss: {avg_train_loss:.4f} | Val RMSE: {v_rmse:.4f} | Val R²: {v_r2:.4f}"
            )

    plt.figure(figsize=(12, 5))
    plt.subplot(1, 2, 1)
    plt.plot(
        range(1, EPOCHS + 1),
        history_train_loss,
        marker="o",
        label="Train Total Loss",
        color="blue",
    )
    plt.title(f"{STATION_NAME} Training Loss")
    plt.grid(True)
    plt.legend()
    plt.subplot(1, 2, 2)
    plt.plot(
        range(1, EPOCHS + 1),
        history_val_rmse,
        marker="s",
        label="Validation RMSE",
        color="red",
    )
    plt.title(f"{STATION_NAME} Validation RMSE")
    plt.grid(True)
    plt.legend()
    plot_path = os.path.join(OUTPUT_DIR, f"Training_Curves_{STATION_NAME}.png")
    plt.tight_layout()
    plt.savefig(plot_path, dpi=300)
    plt.close()

    print(f"💾 正在生成 {STATION_NAME} 的最终预测文件...")
    model.load_state_dict(torch.load(model_save_path, map_location=device))
    model.eval()

    all_preds = []
    with torch.no_grad():
        for batch_X, _, _, _ in all_loader:
            all_preds.append(model(batch_X.to(device)).cpu().numpy())
    all_preds = np.vstack(all_preds)

    for i, step in enumerate(FORECAST_STEPS_LIST):
        df[f"Pred_STEC_{step}steps"] = all_preds[:, i]

    df_test_period = df.iloc[test_idx]
    metrics_data = []
    for i, step in enumerate(FORECAST_STEPS_LIST):
        valid_sub = df_test_period[
            [f"True_STEC_{step}steps", f"Pred_STEC_{step}steps"]
        ].dropna()
        metrics_data.append(
            {
                "Station": STATION_NAME,
                "Forecast_Step": f"{step}steps",
                "R2_Score": r2_score(
                    valid_sub[f"True_STEC_{step}steps"].values,
                    valid_sub[f"Pred_STEC_{step}steps"].values,
                ),
                "RMSE_TECU": np.sqrt(
                    mean_squared_error(
                        valid_sub[f"True_STEC_{step}steps"].values,
                        valid_sub[f"Pred_STEC_{step}steps"].values,
                    )
                ),
                "MAE_TECU": mean_absolute_error(
                    valid_sub[f"True_STEC_{step}steps"].values,
                    valid_sub[f"Pred_STEC_{step}steps"].values,
                ),
            }
        )

    df = df.sort_values(["Date", "Time", "Sat"]).reset_index(drop=True)
    for step in FORECAST_STEPS_LIST:
        df[f"Time_{step}steps"] = df[f"Time_{step}steps"].fillna(
            df["Full_DateTime"] + pd.Timedelta(seconds=step * 30)
        )
        df[f"Time_{step}steps"] = pd.to_datetime(df[f"Time_{step}steps"]).dt.strftime(
            "%Y-%m-%d %H:%M:%S"
        )

    keep_cols = ["Sat"] + [
        f"{prefix}_{step}steps"
        for step in FORECAST_STEPS_LIST
        for prefix in ["Time", "True_STEC", "Pred_STEC"]
    ]
    df_final = df[keep_cols]

    results_csv_path = os.path.join(
        OUTPUT_DIR, f"Predictions_{STATION_NAME}_PINN_DNN.csv"
    )
    df_final.to_csv(results_csv_path, index=False)
    pd.DataFrame(metrics_data).to_csv(
        os.path.join(OUTPUT_DIR, f"Metrics_{STATION_NAME}_PINN_DNN.csv"), index=False
    )
    print(f"✅ {STATION_NAME} 测站处理完毕！\n")

print("所有 6 个测站的独立 5维 参数加载、训练与预测处理完成")
