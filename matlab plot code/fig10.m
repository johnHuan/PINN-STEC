
clear; clc; close all;
warning('off', 'all');

% =========================================================================
% 1. ⚙️ 全局标签与高级配色配置
% =========================================================================
STATIONS = {'ABPO', 'GANP', 'KRGG', 'MAR7', 'NKLG', 'WUH2'};
MODELS = {'PINN', 'PatchTST', 'ConvLSTM'};

% 🎨 顶刊极简高级配色方案
color_pinn  = [0.8500, 0.2250, 0.0980]; % 红
color_patch = [0.5000, 0.5000, 0.5000]; % 灰
color_conv  = [0.0000, 0.4470, 0.7410]; % 蓝

% =========================================================================
% 2. 📂 定义三个 CSV 文件的绝对路径
% =========================================================================
path_pinn = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\pinn_dnn_full\注意力\贝叶斯\Overall_Metrics_PINN_DNN.csv";
path_conv = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\baseline_convlstm\循环\Overall_Metrics_ConvLSTM.csv";
path_patch = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\baseline_patchtst\Overall_Metrics_PatchTST.csv";

if ~exist(path_pinn, 'file'), error('找不到 PINN 文件: %s', path_pinn); end
if ~exist(path_conv, 'file'), error('找不到 ConvLSTM 文件: %s', path_conv); end
if ~exist(path_patch, 'file'), error('找不到 PatchTST 文件: %s', path_patch); end

% =========================================================================
% 3. 📥 读取 CSV 文件并提取数据列
% =========================================================================
fprintf('🔄 正在读取 CSV 文件数据...\n');
df_pinn = readtable(path_pinn, 'PreserveVariableNames', true);
df_conv = readtable(path_conv, 'PreserveVariableNames', true);
df_patch = readtable(path_patch, 'PreserveVariableNames', true);

pinn_R2   = df_pinn.R2_Score;   pinn_RMSE = df_pinn.RMSE_TECU;
pinn_MAE  = df_pinn.MAE_TECU;   pinn_rho  = df_pinn.Pearson_Rho;

conv_R2   = df_conv.R2_Score;   conv_RMSE = df_conv.RMSE_TECU;
conv_MAE  = df_conv.MAE_TECU;   conv_rho  = df_conv.Pearson_Rho;

patch_R2   = df_patch.R2_Score; patch_RMSE = df_patch.RMSE_TECU;
patch_MAE  = df_patch.MAE_TECU; patch_rho  = df_patch.Pearson_Rho;

% =========================================================================
% 4. 🧮 自动矩阵拼装
% =========================================================================
data_R2   = [pinn_R2, patch_R2, conv_R2];
data_RMSE = [pinn_RMSE, patch_RMSE, conv_RMSE];
data_MAE  = [pinn_MAE, patch_MAE, conv_MAE];
data_rho  = [pinn_rho, patch_rho, conv_rho];

all_data = {data_R2, data_RMSE, data_MAE, data_rho};
all_titles = {'(a).R^2 Comparison', '(b).RMSE Comparison', ...
              '(c).MAE Comparison', '(d).\rho Comparison'};

% =========================================================================
% 5. 🎨 渲染 2x2 全景大画布 (精确数值控制版)
% =========================================================================
fprintf('🎨 正在绘制全景指标柱状图...\n');
fig = figure('Position', [100, 100, 1400, 800], 'Color', 'w');

% 🌟🌟🌟【核心修改区：准确数值控制间距】🌟🌟🌟
margin_left   = 0.06;  % 距离左侧边缘的空白
margin_bottom = 0.08;  % 距离底部边缘的空白
gap_x         = 0.03;  % 【左右子图】的横向距离 (调大变宽)
gap_y         = 0.02;  % 【上下子图】的纵向距离 (调大变高)
% 自动推算每个子图的高宽
w = (1 - margin_left - 0.05 - gap_x) / 2;
h = (1 - margin_bottom - 0.12 - gap_y) / 2;

% 构建4个子图的精确坐标矩阵 [x, y, width, height]
positions = [
    margin_left,             margin_bottom + h + gap_y, w, h; % i=1 (左上)
    margin_left + w + gap_x, margin_bottom + h + gap_y, w, h; % i=2 (右上)
    margin_left,             margin_bottom,             w, h; % i=3 (左下)
    margin_left + w + gap_x, margin_bottom,             w, h  % i=4 (右下)
];

for i = 1:4
    % 绝对定位生成坐标系
    ax = axes('Position', positions(i, :));
    hold(ax, 'on'); 
    
    % 🌟【核心修改区：横坐标间隔为2】🌟
    x_locs = 2:2:12; 
    b = bar(ax, x_locs, all_data{i}, 'grouped');
    
    % 赋予高级配色与黑色描边
    b(1).FaceColor = color_pinn;  b(1).EdgeColor = 'k'; b(1).LineWidth = 1.0;
    b(2).FaceColor = color_patch; b(2).EdgeColor = 'k'; b(2).LineWidth = 1.0;
    b(3).FaceColor = color_conv;  b(3).EdgeColor = 'k'; b(3).LineWidth = 1.0;
    
    % 设置X轴基准
    set(ax, 'XTick', x_locs, 'FontName', 'Times New Roman', ...
        'FontSize', 14, 'TickDir', 'in', 'LineWidth', 1.2);
    xlim(ax, [0, 14]); % 锁死物理边界包裹柱子
    
    % 隐藏第一行的 X 轴文字 (共用横坐标)
    if i == 1 || i == 2
        xticklabels(ax, {});
    else
        xticklabels(ax, STATIONS);
    end
    
    % 🌟【核心修改区：R² 和 ρ 间隔0.2，从0开始】🌟
    if i == 1 || i == 4 
        ylim(ax, [0, 1.15]); 
        yticks(ax, 0:0.2:1); 
    else 
        max_val = max(all_data{i}(:));
        ylim(ax, [0, max_val * 1.2]); 
    end
    
    % 🌟【核心修改区：纵坐标 Value 只要第一列有】🌟
    if i == 1 || i == 3
        ylabel(ax, 'Value', 'FontName', 'Times New Roman', 'FontWeight', 'bold', 'FontSize', 15);
    end
    
    % 🌟【核心修改区：小标题左上角 & 彻底透明】🌟
    text(ax, 0.02, 0.96, all_titles{i}, 'Units', 'normalized', ...
        'FontName', 'Times New Roman', 'FontWeight', 'bold', 'FontSize', 15, ...
        'HorizontalAlignment', 'left', 'VerticalAlignment', 'top', ...
        'BackgroundColor', 'none'); % none = 透明
    
    % 虚线网格与全封闭边框
    grid(ax, 'on'); ax.YGrid = 'on'; ax.XGrid = 'off'; 
    ax.GridLineStyle = '--'; ax.GridAlpha = 0.4;
    box(ax, 'on'); 
end

% =========================================================================
% 6. 🏆 顶部生成图例 (并将颜色矩阵拉长)
% =========================================================================
ax_dummy = axes('Position', [0, 0, 1, 1], 'Visible', 'off'); hold(ax_dummy, 'on');
h1 = bar(ax_dummy, NaN, 'FaceColor', color_pinn, 'EdgeColor', 'k');
h2 = bar(ax_dummy, NaN, 'FaceColor', color_patch, 'EdgeColor', 'k');
h3 = bar(ax_dummy, NaN, 'FaceColor', color_conv, 'EdgeColor', 'k');

leg = legend(ax_dummy, [h1, h2, h3], MODELS, 'Orientation', 'horizontal', 'Location', 'north');
set(leg, 'FontName', 'Times New Roman', 'FontSize', 14, 'FontWeight', 'bold', 'Box', 'off');
leg.Position(2) = 0.90; % 控制图例靠最顶部

% 🌟【核心修改区：拉长颜色矩阵】🌟
try
    % MATLAB 隐藏属性：[宽度, 高度] 控制图例色块尺寸
    leg.ItemTokenSize = [60, 15]; 
catch
    % 老版本兼容跳过
end

fprintf('🎉 绘制完成！所有的间距都可以通过修改 gap_x 和 gap_y 精确控制。\n');

% ================
% % 7. 高清保存模块 (基于您的原始代码增强)
% % % ==========================================
save_dir = "D:\study\tec\修改意见\mat\成果图";
if ~exist(save_dir, 'dir'); mkdir(save_dir); end
save_name = fullfile(save_dir, 'fig10.png'); 

% 顶部隐形防吞噬锚点
annotation('textbox', [0.45, 0.99, 0.1, 0.01], 'String', ' ', ...          
           'EdgeColor', 'none', 'BackgroundColor', 'none'); 

% 自动保存图片
try
    exportgraphics(gcf, save_name, 'Resolution', 2400); 
catch
    print(gcf, save_name, '-dpng', '-r1200');
end
fprintf('✅ 绘图完成！图片已成功保存至: %s\n', save_name);