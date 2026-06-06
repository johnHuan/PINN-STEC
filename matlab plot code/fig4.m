
clear; clc; close all;
warning('off', 'all');

% =========================================================================
% 1. 📂 定义三个 CSV 文件的绝对路径 (请确认路径完全无误)
% =========================================================================
path_conv  = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\baseline_convlstm\循环\Taylor_Metrics_ConvLSTM.csv";
path_patch = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\baseline_patchtst\Taylor_Metrics_PatchTST.csv";
path_pinn  = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\pinn_dnn_full\注意力\贝叶斯\Taylor_Metrics_PINN.csv";

if ~exist(path_conv, 'file'), error('找不到 ConvLSTM 文件: %s', path_conv); end
if ~exist(path_patch, 'file'), error('找不到 PatchTST 文件: %s', path_patch); end
if ~exist(path_pinn, 'file'), error('找不到 PINN 文件: %s', path_pinn); end

% =========================================================================
% 2. 📥 读取 CSV 文件并提取全局指标 (ALL_STATIONS_OVERALL)
% =========================================================================
fprintf('🔄 正在读取泰勒图指标数据...\n');

% 封装一个局部函数用于提取数据
function [rho, sd, bias] = extract_overall_metrics(file_path)
    df = readtable(file_path, 'PreserveVariableNames', true);
    % 找到全局融合的那一行 (ALL_STATIONS_OVERALL)
    idx = find(strcmp(df.Station, 'ALL_STATIONS_OVERALL'));
    if isempty(idx)
        idx = height(df); % 如果没找到，默认取最后一行
    end
    rho  = df.Correlation_Rho(idx);
    sd   = df.Normalised_SD(idx);
    bias = df.Normalised_Bias(idx);
end

% 提取三大模型数据
[conv_rho, conv_sd, conv_bias]   = extract_overall_metrics(path_conv);
[patch_rho, patch_sd, patch_bias] = extract_overall_metrics(path_patch);
[pinn_rho, pinn_sd, pinn_bias]   = extract_overall_metrics(path_pinn);

% 组装绘图矩阵 (顺序: PINN, PatchTST, ConvLSTM)
MODELS    = {'PINN', 'PatchTST', 'ConvLSTM'};
RHO       = [pinn_rho, patch_rho, conv_rho];
NORM_SD   = [pinn_sd, patch_sd, conv_sd];
NORM_BIAS = [pinn_bias, patch_bias, conv_bias];

fprintf('✅ 数据提取成功！\n');
fprintf('   PINN     -> Rho: %.4f | SD: %.4f | Bias: %.4f\n', pinn_rho, pinn_sd, pinn_bias);
fprintf('   PatchTST -> Rho: %.4f | SD: %.4f | Bias: %.4f\n', patch_rho, patch_sd, patch_bias);
fprintf('   ConvLSTM -> Rho: %.4f | SD: %.4f | Bias: %.4f\n', conv_rho, conv_sd, conv_bias);

% =========================================================================
% 3. 🎨 渲染泰勒图底座 (直角坐标系叠加极坐标系)
% =========================================================================
MAX_SD = 1.5; % 坐标轴最大范围设定为 1.5 (与参考图一致)

fprintf('🎨 正在渲染高级泰勒图...\n');
fig = figure('Position', [100, 100, 800, 850], 'Color', 'w');

% 调整绘图区，给底部的 Colorbar 留出空间
ax = axes('Position', [0.12, 0.22, 0.75, 0.72]); 
hold on; 
box off; 
axis square;
xlim([0, MAX_SD]); ylim([0, MAX_SD]);

% 坐标轴基础设置
set(ax, 'TickDir', 'in', 'LineWidth', 1.2, 'FontName', 'Times New Roman', 'FontSize', 13);
set(ax, 'XTick', 0:0.25:MAX_SD, 'YTick', 0:0.25:MAX_SD);
ylabel('Normalised standard deviation', 'FontName', 'Times New Roman', 'FontSize', 15);

% --- 3.1 画出相关系数 (Rho) 绿色辐射线 ---
rho_ticks = [0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 0.95, 0.99];
color_green = [0.55 0.75 0.55]; % 淡绿色
for rho = rho_ticks
    ang = acos(rho);
    plot([0, MAX_SD*cos(ang)], [0, MAX_SD*sin(ang)], '-', 'Color', color_green, 'LineWidth', 1.2);
    
    txt_x = 1.02 * MAX_SD * cos(ang);
    txt_y = 1.02 * MAX_SD * sin(ang);
    rot_angle = rad2deg(ang) - 90; 
    text(txt_x, txt_y, num2str(rho), 'Color', [0 0.5 0], 'FontName', 'Times New Roman', ...
         'FontSize', 12, 'Rotation', rot_angle, 'HorizontalAlignment', 'center', ...
         'VerticalAlignment', 'bottom');
end
text(1.08*MAX_SD*cos(pi/4), 1.08*MAX_SD*sin(pi/4), 'Correlation', 'Color', [0 0.5 0], ...
     'FontName', 'Times New Roman', 'FontSize', 13, 'Rotation', -45, 'HorizontalAlignment', 'center');

% --- 3.2 画出 CRMSE (Error Std. Dev.) 蓝色虚线同心圆 ---
crmse_ticks = 0.25:0.25:MAX_SD+0.5;
color_blue = [0.2 0.2 0.7]; % 深蓝色
for r = crmse_ticks
    t = linspace(0, pi, 200);
    x = 1 + r*cos(t);
    y = r*sin(t);
    valid = (x >= 0) & (x <= MAX_SD) & (y >= 0) & (y <= MAX_SD) & ((x.^2 + y.^2) <= MAX_SD^2);
    if any(valid)
        plot(x(valid), y(valid), ':', 'Color', color_blue, 'LineWidth', 1.5);
        
        % 🌟 修改点：精确计算 135度的位置，设置 45 度切线旋转角，加上纯白背景遮罩
        if r == 0.25 || r == 0.5 || r == 0.75 || r == 1.0
            t_txt = 3*pi/4; % 落在 135 度角上
            text(1 + r*cos(t_txt), r*sin(t_txt), sprintf('%.3f', r), 'Color', color_blue, ...
                 'Rotation', 45, 'FontSize', 11, 'FontName', 'Times New Roman', ...
                 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
                 'BackgroundColor', 'w', 'Margin', 0.5); % 白底+居中 对准切线完美切断虚线
        end
    end
end
text(0.08, 1.45, 'Error Std. Dev.', 'Color', color_blue, 'Rotation', 40, 'FontSize', 12, 'FontName', 'Times New Roman','Position',[0.0825 1.38 1.4210854715202e-14]);

% --- 3.3 画出外轮廓与参考圆 (SD=1) ---
t_arc = linspace(0, pi/2, 200);
plot(MAX_SD*cos(t_arc), MAX_SD*sin(t_arc), 'k-', 'LineWidth', 1.2); 
plot(cos(t_arc), sin(t_arc), 'k--', 'LineWidth', 1.5); 

% =========================================================================
% 4. 📍 投射模型数据点与颜色映射
% =========================================================================
text(1, 0, 'Expected', 'Color', [0.4 0.3 0.6], 'FontName', 'Times New Roman', 'FontSize', 14, 'HorizontalAlignment', 'center');

colormap(jet(256)); 
try caxis([-0.1, 0.1]); catch, clim([-0.1, 0.1]); end 

% 循环绘制各个模型点
for i = 1:length(MODELS)
    x = NORM_SD(i) * cos(acos(RHO(i)));
    y = NORM_SD(i) * sin(acos(RHO(i)));
    
    scatter(x, y, 90, NORM_BIAS(i), 'filled', 'MarkerEdgeColor', 'w', 'LineWidth', 1.0);
    
    text(x + 0.02, y - 0.03, MODELS{i}, 'FontName', 'Times New Roman', 'FontSize', 12, ...
         'FontWeight', 'bold', 'HorizontalAlignment', 'left', 'Color', 'k');
end

% =========================================================================
% 5. 🌈 底部 Colorbar 设置
% =========================================================================
cb = colorbar('southoutside');
cb.Position = [0.12 0.148235294117646 0.75 0.035]; 
cb.TickDirection = 'out';
cb.LineWidth = 1.0;
cb.Ticks = -0.08:0.04:0.08; 
xlabel(cb, 'Normalised Bias', 'FontName', 'Times New Roman', 'FontSize', 14, 'FontWeight', 'bold');

fprintf('🎉 绘制完成！蓝圈刻度值已呈切线角度完美连贯。\n');



% % ==========================================
% % 7. 高清保存模块 (基于您的原始代码增强)
% % ==========================================
% save_dir = "D:\study\tec\修改意见\mat\成果图";
% if ~exist(save_dir, 'dir'); mkdir(save_dir); end
% save_name = fullfile(save_dir, 'fig4.png'); % 改了个名字避免覆盖 fig9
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