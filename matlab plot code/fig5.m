
clear; clc; close all;
warning('off', 'all');
% =========================================================================
% 1. ⚙️ 全局标签与高级配色配置
% =========================================================================
STATIONS = {'ABPO', 'GANP', 'KRGG', 'MAR7', 'NKLG', 'WUH2'};

% 🌟🌟🌟【核心修改区：顺序对调 GIM 在前，CCL 在后】🌟🌟🌟
MODELS = {'GIM      ', 'CCL      '};

color_gim  = [0.8500, 0.2250, 0.0980]; % 红 (GIM - 左)
color_ccl  = [0.0000, 0.4470, 0.7410]; % 蓝 (CCL - 右)

% =========================================================================
% 2. 📂 定义两个 CSV 文件的绝对路径 
% =========================================================================
path_ccl = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\pinn_dnn_full\注意力\CCL\1\Overall_Metrics_CCL.csv";
path_gim = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\pinn_dnn_full\注意力\贝叶斯\Overall_Metrics_PINN_DNN.csv"; % 您的真实GIM路径
if ~exist(path_ccl, 'file'), error('找不到 CCL 文件: %s', path_ccl); end
if ~exist(path_gim, 'file'), error('找不到 GIM 文件: %s', path_gim); end
% =========================================================================
% 3. 📥 读取 CSV 文件并提取数据列
% =========================================================================
fprintf('🔄 正在读取 CSV 文件数据...\n');
df_ccl = readtable(path_ccl, 'PreserveVariableNames', true);
df_gim = readtable(path_gim, 'PreserveVariableNames', true);
ccl_R2   = df_ccl.R2_Score;   ccl_RMSE = df_ccl.RMSE_TECU;
ccl_MAE  = df_ccl.MAE_TECU;   ccl_rho  = df_ccl.Pearson_Rho;
gim_R2   = df_gim.R2_Score;   gim_RMSE = df_gim.RMSE_TECU;
gim_MAE  = df_gim.MAE_TECU;   gim_rho  = df_gim.Pearson_Rho;
% =========================================================================
% 4. 🧮 自动矩阵拼装 (GIM 放在左侧，CCL 放在右侧)
% =========================================================================
data_R2   = [gim_R2, ccl_R2];
data_RMSE = [gim_RMSE, ccl_RMSE];
data_MAE  = [gim_MAE, ccl_MAE];
data_rho  = [gim_rho, ccl_rho];
all_data = {data_R2, data_RMSE, data_MAE, data_rho};
all_titles = {'(a).R^2 Comparison', '(b).RMSE Comparison', ...
              '(c).MAE Comparison', '(d).\rho Comparison'};
% =========================================================================
% 5. 🎨 渲染 2x2 全景大画布 (精确数值控制版)
% =========================================================================
fprintf('🎨 正在绘制全景指标柱状图...\n');
fig = figure('Position', [100, 100, 1400, 800], 'Color', 'w');

margin_left   = 0.06;  
margin_bottom = 0.08;  
gap_x         = 0.03;  
gap_y         = 0.02;  

% 高度极致压缩，榨干顶部留白
w = (1 - margin_left - 0.05 - gap_x) / 2;
h = (1 - margin_bottom - 0.06 - gap_y) / 2; 

positions = [
    margin_left,             margin_bottom + h + gap_y, w, h; % i=1 (左上)
    margin_left + w + gap_x, margin_bottom + h + gap_y, w, h; % i=2 (右上)
    margin_left,             margin_bottom,             w, h; % i=3 (左下)
    margin_left + w + gap_x, margin_bottom,             w, h  % i=4 (右下)
];
for i = 1:4
    ax = axes('Position', positions(i, :));
    hold(ax, 'on'); 
    
    x_locs = 2:2:12; 
    b = bar(ax, x_locs, all_data{i}, 'grouped');
    
    % 🌟🌟🌟【核心修改区：颜色绑定对调】🌟🌟🌟
    b(1).FaceColor = color_gim;  b(1).EdgeColor = 'k'; b(1).LineWidth = 1.0;
    b(2).FaceColor = color_ccl;  b(2).EdgeColor = 'k'; b(2).LineWidth = 1.0;
    
    set(ax, 'XTick', x_locs, 'FontName', 'Times New Roman', ...
        'FontSize', 14, 'TickDir', 'in', 'LineWidth', 1.2);
    xlim(ax, [0, 14]); 
    
    if i == 1 || i == 2
        xticklabels(ax, {});
    else
        xticklabels(ax, STATIONS);
    end
    
    % 🌟🌟🌟【核心修改区：单独定制 rho 的坐标轴】🌟🌟🌟
    if i == 1 % R2 保持 0~1
        ylim(ax, [0, 1.15]); 
        yticks(ax, 0:0.2:1); 
    elseif i == 4 % rho 从 0.95 开始，间隔 0.01 (上限给1.02，为了给标题留点空间)
        ylim(ax, [0.95, 1.005]); 
        yticks(ax, 0.95:0.01:1.0); 
    else % RMSE 和 MAE
        max_val = max(all_data{i}(:));
        ylim(ax, [0, max_val * 1.2]); 
    end
    
    if i == 1 || i == 3
        ylabel(ax, 'Value', 'FontName', 'Times New Roman', 'FontWeight', 'bold', 'FontSize', 15);
    end
    
    text(ax, 0.02, 0.96, all_titles{i}, 'Units', 'normalized', ...
        'FontName', 'Times New Roman', 'FontWeight', 'bold', 'FontSize', 15, ...
        'HorizontalAlignment', 'left', 'VerticalAlignment', 'top', ...
        'BackgroundColor', 'none'); 
    
    grid(ax, 'on'); ax.YGrid = 'on'; ax.XGrid = 'off'; 
    ax.GridLineStyle = '--'; ax.GridAlpha = 0.4;
    box(ax, 'on'); 
end
% =========================================================================
% 6. 🏆 顶部生成图例
% =========================================================================
ax_dummy = axes('Position', [0, 0, 1, 1], 'Visible', 'off'); hold(ax_dummy, 'on');

% 🌟🌟🌟【核心修改区：图例绑定对调】🌟🌟🌟
h1 = bar(ax_dummy, NaN, 'FaceColor', color_gim, 'EdgeColor', 'k');
h2 = bar(ax_dummy, NaN, 'FaceColor', color_ccl, 'EdgeColor', 'k');

leg = legend(ax_dummy, [h1, h2], MODELS, 'Orientation', 'horizontal', 'Location', 'north');
set(leg, 'FontName', 'Times New Roman', 'FontSize', 14, 'FontWeight', 'bold', 'Box', 'off');
leg.Position(2) = 0.96; % 图例顶满

try
    leg.ItemTokenSize = [100, 15]; 
catch
end
fprintf('🎉 绘制完成！红左蓝右调换完毕，rho 坐标系已精准锁定 0.95~1.00。\n');


% % ================
% % % 7. 高清保存模块 (基于您的原始代码增强)
% % % % ==========================================
% save_dir = "D:\study\tec\修改意见\mat\成果图";
% if ~exist(save_dir, 'dir'); mkdir(save_dir); end
% save_name = fullfile(save_dir, 'fig5.png'); 
% 
% % 顶部隐形防吞噬锚点
% annotation('textbox', [0.45, 0.99, 0.1, 0.01], 'String', ' ', ...          
%            'EdgeColor', 'none', 'BackgroundColor', 'none'); 
% 
% % 自动保存图片
% try
%     exportgraphics(gcf, save_name, 'Resolution', 2400); 
% catch
%     print(gcf, save_name, '-dpng', '-r1200');
% end
% fprintf('✅ 绘图完成！图片已成功保存至: %s\n', save_name);