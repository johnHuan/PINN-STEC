
clear; clc; close all;
warning('off', 'all');

%% 0. ⚙️ 全局排版参数设置 (你可以在这里随意调节间距)
font_name = 'Times New Roman'; % 全局统一字体

% --- 📐 布局参数调节区 ---
left_margin   = 0.05;  % 图框距离画布最左侧的空白 (留给 Latitude 标签)
right_margin  = 0.02;  % 图框距离画布最右侧的空白
bottom_margin = 0.10;  % 图框距离画布底部的空白
top_margin    = 0.05;  % 图框距离画布顶部的空白
gap           = 0.01;  % ✨ 这里控制间距！相邻子图之间的距离 (调大变宽，调小变紧凑)

% 自动推算每个子图的宽度和高度，保证完美对齐不重叠
plot_width  = (1 - left_margin - right_margin - 2 * gap) / 3;
plot_height = 1 - bottom_margin - top_margin;

% 生成三个子图的绝对坐标框 [左, 底, 宽, 高]
plot_positions = {
    [left_margin, bottom_margin, plot_width, plot_height], ...                                 % (a) 左侧
    [left_margin + plot_width + gap, bottom_margin, plot_width, plot_height], ...              % (b) 中间
    [left_margin + 2 * (plot_width + gap), bottom_margin, plot_width, plot_height]             % (c) 右侧
};

%% 1. 🌍 测站基础信息配置
stations = {'WUH2', 'ABPO', 'GANP', 'NKLG', 'KRGG', 'MAR7'};
lats = [30.52, -19.01, -0.69,  0.3539, -49.35, 60.5951];
lons = [114.35, 47.22,  73.15, 9.6723,  70.25, 17.2584];

%% 2. 📊 自动读取 CSV 并计算 4 步长平均 RMSE
rmse_matrix = zeros(length(stations), 3); 
models = {'PINN', 'ConvLSTM', 'PatchTST'};

for i = 1:length(stations)
    st = stations{i};
    % --- 构造三个模型的 CSV 路径 ---
    path_pinn = sprintf('D:\\study\\tec\\修改意见\\解算STEC\\result\\Model_Outputs\\pinn_dnn_full\\注意力\\贝叶斯\\Predictions_%s_PINN_DNN.csv', st);
    path_conv = sprintf('D:\\study\\tec\\修改意见\\解算STEC\\result\\Model_Outputs\\baseline_convlstm\\循环\\%s\\Observation_vs_Prediction_%s.csv', st, st);
    path_patch = sprintf('D:\\study\\tec\\修改意见\\解算STEC\\result\\Model_Outputs\\baseline_patchtst\\Predictions_%s_PatchTST_PureLow.csv', st);
    
    paths = {path_pinn, path_conv, path_patch};
    
    for m = 1:3
        try
            tbl = readtable(paths{m});
            rmse_10  = sqrt(mean((tbl.True_STEC_10steps - tbl.Pred_STEC_10steps).^2, 'omitnan'));
            rmse_30  = sqrt(mean((tbl.True_STEC_30steps - tbl.Pred_STEC_30steps).^2, 'omitnan'));
            rmse_60  = sqrt(mean((tbl.True_STEC_60steps - tbl.Pred_STEC_60steps).^2, 'omitnan'));
            rmse_120 = sqrt(mean((tbl.True_STEC_120steps - tbl.Pred_STEC_120steps).^2, 'omitnan'));
            rmse_matrix(i, m) = mean([rmse_10, rmse_30, rmse_60, rmse_120]);
        catch
            fprintf('⚠️ 未找到或读取失败: %s\n', paths{m});
            rmse_matrix(i, m) = NaN; 
        end
    end
end

%% 3. 🎨 颜色分级与图例配置
colors = [
    0.29, 0.60, 0.29;   % < 2.0 (深绿)
    0.55, 0.77, 0.29;   % 2.0 - 6.0 (浅绿)
    0.95, 0.90, 0.25;   % 6.0 - 8.0 (黄)
    0.90, 0.50, 0.15;   % 8.0 - 45.0 (橙)
    0.85, 0.15, 0.15    % > 45.0 (红)
];
ranges = [0, 2, 6, 8, 45, inf];
labels = {'< 2.0', '2.0 - 6.0', '6.0 - 8.0', '8.0 - 45.0', '> 45.0'};

%% 4. 🗺️ 开始绘制 1x3 组图
fig = figure('Position', [50, 100, 1500, 450], 'Color', 'w');
titles_list = {'(a) PINN', '(b) ConvLSTM', '(c) PatchTST'};

for k = 1:3
    gx = geoaxes(fig, 'Position', plot_positions{k}); 
    geobasemap(gx, 'grayland'); 
    hold(gx, 'on');
    
    current_rmse = rmse_matrix(:, k);
    
    % --- 绘制真实数据点 ---
    for i = 1:5
        idx = current_rmse >= ranges(i) & current_rmse < ranges(i+1) & ~isnan(current_rmse);
        if any(idx)
            geoscatter(gx, lats(idx), lons(idx), 100, colors(i,:), 'filled', ...
                'MarkerEdgeColor', 'k', 'LineWidth', 1.0, 'MarkerFaceAlpha', 0.9);
        end
    end
    
    % --- 生成独立图例 ---
    h_leg = gobjects(5, 1);
    for i = 1:5
        h_leg(i) = geoscatter(gx, NaN, NaN, 80, colors(i,:), 'filled', ...
            'MarkerEdgeColor', 'k', 'LineWidth', 1.0);
    end
    
    lgd = legend(gx, h_leg, labels, 'Location', 'southwest', ...
        'FontSize', 9, 'FontName', font_name);
    title(lgd, 'RMSE', 'FontWeight', 'bold', 'FontSize', 10, 'FontName', font_name);
    legend(gx, 'boxoff');
    
    % 强行锁定为完整的全球视野
    geolimits(gx, [-80 80], [-160 160]); 
    
    % --- 将模型标题钉在地图内部左上角 ---
    text(gx, 78, -166 , titles_list{k}, 'FontName', font_name, ...
        'FontSize', 14, 'FontWeight', 'bold', 'Color', 'k', ...
        'HorizontalAlignment', 'left', 'BackgroundColor', 'none');
    
    % --- 添加站点文字标注 ---
    for j = 1:length(stations)
        text(gx, lats(j), lons(j) + 7, stations{j}, ...
            'FontName', font_name, 'FontSize', 10, 'FontWeight', 'bold', 'Color', 'k'); 
    end
    
    % --- 坐标轴与比例尺修饰 ---
    gx.LatitudeLabel.String = '';
    gx.LongitudeLabel.String = '';
    gx.Scalebar.Visible = 'off';
    
    % 修改自带的刻度字体为 Times New Roman
    gx.FontName = font_name;
    
    % 仅隐藏后两列的纵轴 (Y轴) 刻度，让三者共用第一列的纵轴
    if k == 2 || k == 3
        gx.LatitudeAxis.TickLabels = {}; 
    end
end

%% 5. 👑 绘制全局共用坐标名称
% 共用 Y 轴 (Latitude) 标签
annotation(fig, 'textbox', [0.01, 0.45, 0.03, 0.1], 'String', 'Latitude', ...
    'FontName', font_name, 'FontSize', 16, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'center', 'EdgeColor', 'none', 'Rotation', 90);

fprintf('🎉 代码已更新！全局应用 Times New Roman 字体，可通过修改 gap 变量自由调整间距。\n');



% ================
% % 7. 高清保存模块 (基于您的原始代码增强)
% % % ==========================================
save_dir = "D:\study\tec\修改意见\mat\成果图";
if ~exist(save_dir, 'dir'); mkdir(save_dir); end
save_name = fullfile(save_dir, 'fig6.png'); % 改了个名字避免覆盖 fig9

% 顶部隐形防吞噬锚点
annotation('textbox', [0.45, 0.99, 0.1, 0.01], 'String', ' ', ...          
           'EdgeColor', 'none', 'BackgroundColor', 'none'); 

% 自动保存图片
try
    exportgraphics(gcf, save_name, 'Resolution', 1200); 
catch
    print(gcf, save_name, '-dpng', '-r1200');
end
fprintf('✅ 绘图完成！图片已成功保存至: %s\n', save_name);