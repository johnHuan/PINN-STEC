
clear; clc; close all;
warning('off', 'all');

% =========================================================================
% 1. ⚙️ 全局配置与特征定义
% =========================================================================
% 你的 6 个测站
stations = {'ABPO', 'GANP', 'KRGG', 'MAR7', 'NKLG', 'WUH2'};

% ⚠️ 已经为你补齐了第 18 个特征：'\Delta STEC_{30m}'
features = {'Hour(Sin)', 'Hour(Cos)', 'STEC_{GIM}', 'Elevation', 'Azimuth', ...
            'IPP_{Lat}', 'IPP_{Lon}', 'VTEC_{GIM}', 'IMF B_z', 'V_{sw}', ...
            'P_{dyn}', 'Kp', 'Dst', 'F10.7', 'AE', '\Delta STEC_{5m}', '\Delta STEC_{15m}', '\Delta STEC_{30m}'};

% CSV 文件路径 (填入你生成的真实 Attention_Weights.csv 路径)
csv_file = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\pinn_dnn_full\注意力\贝叶斯\Attention_Weights.csv";

% =========================================================================
% 2. 📊 智能数据加载
% =========================================================================
if exist(csv_file, 'file')
    fprintf('🎬 正在读取真实注意力权重 CSV...\n');
    df = readtable(csv_file);
    attn_matrix = df{:, 2:end}; 
else
    fprintf('⚠️ 未找到 CSV 文件，请检查路径是否正确！\n');
    return;
end

% =========================================================================
% 3. 🎨 渲染顶级学术热力大图 (使用 imagesc)
% =========================================================================
% 稍微增加了底部留白 (Position 第四个参数和第二个参数)，防止倾斜的字体被遮挡
figure('Position', [100, 150, 1350, 500], 'Color', 'w');
ax = axes;
hold on; 
box off; % 👈 移除了最外面的方框

% 绘制热力图矩阵
imagesc(attn_matrix);

% =========================================================================
% 4. 🖌️ 高阶美化与颜色映射 (Colormap)
% =========================================================================
cmap = customcolormap([0 0.5 1], [0.1 0.3 0.7; 1 1 1; 0.8 0.1 0.1]); 
colormap(cmap);
caxis([0, 1]); 

% =========================================================================
% 5. 🏷️ 坐标轴标签与数值叠加显示
% =========================================================================
% 设置 X 轴
xticks(1:length(features));
xticklabels(features);
xtickangle(45);
xlim([0.5, length(features)+0.5]);

% 设置 Y 轴
yticks(1:length(stations));
yticklabels(stations);
ylim([0.5, length(stations)+0.5]);

% 在格子打上具体数值 (修改为 Times New Roman)
for i = 1:size(attn_matrix, 1)
    for j = 1:size(attn_matrix, 2)
        val = attn_matrix(i, j);
        
        if val > 0.7 || val < 0.3
            t_color = 'w'; 
        else
            t_color = 'k';
        end
        
        text(j, i, sprintf('%.2f', val), ...
            'HorizontalAlignment', 'center', ...
            'FontName', 'Times New Roman', 'FontSize', 12, 'FontWeight', 'bold', 'Color', t_color);
    end
end

% 绘制网格线
for i = 0.5:(size(attn_matrix, 1)+0.5)
    plot([0.5, size(attn_matrix, 2)+0.5], [i, i], 'k-', 'LineWidth', 0.5, 'Color', [0.8 0.8 0.8]);
end
for j = 0.5:(size(attn_matrix, 2)+0.5)
    plot([j, j], [0.5, size(attn_matrix, 1)+0.5], 'k-', 'LineWidth', 0.5, 'Color', [0.8 0.8 0.8]);
end

% =========================================================================
% 6. 🏆 图例与坐标轴字体设置
% =========================================================================
cb = colorbar;
ylabel(cb, 'Learned Attention Weight (\alpha)', 'FontName', 'Times New Roman', 'FontSize', 12, 'FontWeight', 'bold');

% 调整坐标轴全局字体和粗细为 Times New Roman
set(ax, 'FontName', 'Times New Roman', 'FontSize', 11, 'LineWidth', 1.2, 'TickDir', 'out');

% 自动调整边距，确保所有的横纵轴标签都能完美显示不被裁切
ax.Position = [0.08 0.22 0.82 0.72]; 

% 辅助函数：生成高级渐变 colormap
function cmap = customcolormap(positions, colors)
    q = linspace(0, 1, 256);
    cmap = zeros(256, 3);
    for i = 1:3
        cmap(:, i) = interp1(positions, colors(:, i), q, 'linear');
    end
end

% ================
% % 7. 高清保存模块 (基于您的原始代码增强)
% % % ==========================================
save_dir = "D:\study\tec\修改意见\mat\成果图";
if ~exist(save_dir, 'dir'); mkdir(save_dir); end
save_name = fullfile(save_dir, 'fig7.png'); 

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