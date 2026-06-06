
clear; clc; close all;
warning('off', 'all');

% =========================================================================
% 1. ⚙️ 全局配置区
% =========================================================================

FONT_NAME = 'Times New Roman';

% 你的 6 个测站名称
stations = {'ABPO', 'WUH2', 'KRGG', 'NKLG', 'GANP', 'MAR7'};
% CSV 文件所在的统一文件夹路径 (确保最后有斜杠)
base_dir = "D:\study\tec\修改意见\解算STEC\result\CCL\";

% =========================================================================
% 2. 🌍 智能寻找并提取全球统一空间天气驱动数据
% =========================================================================
fprintf('🎬 正在提取全球驱动数据...\n');
base_file = "";
for k = 1:length(stations)
    temp_file = fullfile(base_dir, sprintf("%s_Final_31Days_Weather_CCL.csv", stations{k}));
    if exist(temp_file, 'file')
        base_file = temp_file; break;
    end
end
if base_file == "", error('❌ 致命错误：找不到 CSV 文件！'); end

opts = detectImportOptions(base_file);
df_base = readtable(base_file, opts);
if any(strcmp(df_base.Properties.VariableNames, 'Full_DateTime'))
    df_base.Full_DateTime = datetime(df_base.Full_DateTime);
else
    df_base.Full_DateTime = datetime(string(df_base.Date) + " " + string(df_base.Time));
end
df_base.HourlyTime = datetime(year(df_base.Full_DateTime), month(df_base.Full_DateTime), ...
                               day(df_base.Full_DateTime), hour(df_base.Full_DateTime), 0, 0);

g_base = groupsummary(df_base, 'HourlyTime', 'mean', {'Kp', 'Dst_nT'});
t_axis = g_base{:, 1}; kp_axis = g_base{:, 3}; dst_axis = g_base{:, 4};     

% =========================================================================
% 3. 📐 上帝视角的画布与间距参数配置
% =========================================================================
figure('Position', [50, 20, 1100, 950], 'Color', 'w');

% --- 四周留白 ---
m_L = 0.08;   % 左边缘留白
m_R = 0.05;   % 右边缘留白
m_T = 0.05;   % 上边缘留白
m_B = 0.07;   % 下边缘留白

% --- 核心间距控制区 ---
gap_top = 0.025;  % 顶部 Kp图 和 Bz图 之间的间距
gap_mid = 0.050;  % 上面两张大图 与 下面6宫格 之间的缓冲带间距 (放图例的地方)
gap_row = 0.025;  % 底部6宫格 行与行 之间的上下间距
gap_col = 0.030;  % 底部6宫格 列与列 之间的左右间距

% --- 自动计算区块高度与宽度 ---
H_drv = 0.12; 
W_full = 1 - m_L - m_R;
W_st = (W_full - gap_col) / 2;
H_st = (1 - m_T - m_B - 2*H_drv - gap_top - gap_mid - 2*gap_row) / 3;

% =========================================================================
% 4. 🛰️ 绘制顶层两张大图 (Kp/Dst & Bz)
% =========================================================================
% --- 图 1: Kp & Dst ---
pos_drv1 = [m_L, 1 - m_T - H_drv, W_full, H_drv];
ax_drv1 = axes('Position', pos_drv1); hold on; grid on; box on;
yyaxis left;
stairs(t_axis, kp_axis, 'Color', [0.4 0.6 0.4], 'LineWidth', 1.5);
ylabel('Kp Index', 'FontWeight', 'bold'); ax_drv1.YColor = [0.4 0.6 0.4]; ylim([0, 9.5]);
yyaxis right;
plot(t_axis, dst_axis, '-', 'Color', [0.7 0.2 0.2], 'LineWidth', 1.8);
ylabel('Dst Index (nT)', 'FontWeight', 'bold'); ax_drv1.YColor = [0.7 0.2 0.2]; ylim([min(dst_axis)*1.1, 50]);
title('Geomagnetic Forcing Indicators (Global Drivers)', 'FontName', FONT_NAME, 'FontSize', 13, 'FontWeight', 'bold');

% --- 图 2: IMF Bz ---
pos_drv2 = [m_L, pos_drv1(2) - gap_top - H_drv, W_full, H_drv];
ax_drv2 = axes('Position', pos_drv2); hold on; grid on; box on;
if any(strcmp(df_base.Properties.VariableNames, 'Bz_GSM_nT'))
    g_bz = groupsummary(df_base, 'HourlyTime', 'mean', 'Bz_GSM_nT');
    bz_axis = g_bz{:, 3}; 
    plot(t_axis, bz_axis, 'k-', 'LineWidth', 1.3);
    plot([min(t_axis), max(t_axis)], [0, 0], 'r--', 'LineWidth', 1.0);
    ylabel('IMF B_z (nT)', 'FontWeight', 'bold');
    title('Interplanetary Magnetic Field B_z Component', 'FontName', FONT_NAME, 'FontSize', 13, 'FontWeight', 'bold');
end

% =========================================================================
% 5. 🔄 绘制下方 6 宫格响应图
% =========================================================================
fprintf('📊 开始对 6 个全球测站进行 STEC 数值遍历...\n');
ax_stations = gobjects(1, 6); 

for i = 1:length(stations)
    st_name = stations{i};
    csv_file = fullfile(base_dir, sprintf("%s_Final_31Days_Weather_CCL.csv", st_name));
    
    row = ceil(i / 2);      
    col = mod(i-1, 2) + 1;  
    
    x_pos = m_L + (col-1)*(W_st + gap_col);
    y_pos = m_B + (3-row)*(H_st + gap_row);
    
    ax_stations(i) = axes('Position', [x_pos, y_pos, W_st, H_st]);
    hold on; grid on; box on;
    
    if ~exist(csv_file, 'file')
        title(sprintf('Station: %s (Missing)', st_name)); continue;
    end
    
    df_st = readtable(csv_file, detectImportOptions(csv_file));
    if any(strcmp(df_st.Properties.VariableNames, 'Full_DateTime'))
        df_st.Full_DateTime = datetime(df_st.Full_DateTime);
    else
        df_st.Full_DateTime = datetime(string(df_st.Date) + " " + string(df_st.Time));
    end
    valid_mask = ~isnan(df_st.STEC_CCL) & ~isnan(df_st.STEC_GIM);
    df_st = df_st(valid_mask, :);
    df_st.HourlyTime = datetime(year(df_st.Full_DateTime), month(df_st.Full_DateTime), ...
                                 day(df_st.Full_DateTime), hour(df_st.Full_DateTime), 0, 0);
    g_st = groupsummary(df_st, 'HourlyTime', 'max', {'STEC_CCL', 'STEC_GIM'});
    
    plot(g_st{:,1}, g_st{:,3}, '-', 'Color', [0.85 0.2 0.2], 'LineWidth', 1.8);
    plot(g_st{:,1}, g_st{:,4}, '-', 'Color', [0.15 0.45 0.75], 'LineWidth', 1.8);
    
    ylim([0, max([max(g_st{:,3}), max(g_st{:,4})]) * 1.15]);
    title(sprintf('Station: %s', st_name), 'FontName', FONT_NAME, 'FontSize', 12, 'FontWeight', 'bold');
    
    if col == 1, ylabel('STEC (TECU)', 'FontWeight', 'bold'); end
end

% =========================================================================
% 6. 🏷️ 核心联动、全局修饰与终极防抖渲染
% =========================================================================
valid_axes = ax_stations(isgraphics(ax_stations));
all_axes = [ax_drv1, ax_drv2, valid_axes];
linkaxes(all_axes, 'x');

x_start = datetime(2024, 5, 1, 0, 0, 0);
x_end   = datetime(2024, 5, 31, 0, 0, 0); 
set(all_axes, 'XLim', [x_start, x_end]); 

% --- 添加磁暴阴影区 ---
storm_start = datetime(2024, 5, 10, 0, 0, 0);
storm_end   = datetime(2024, 5, 13, 0, 0, 0);
for ax = all_axes
    y_lims = ax.YLim; 
    patch(ax, [storm_start storm_end storm_end storm_start], [y_lims(1) y_lims(1) y_lims(2) y_lims(2)], ...
          [0.5 0.5 0.5], 'FaceAlpha', 0.08, 'EdgeColor', 'none', 'HandleVisibility', 'off');
end

% 🌟 完美间隔6天
tick_dates = datetime(2024, 5, [1, 7, 13, 19, 25, 31]); 
set(all_axes, 'XTick', tick_dates);

% 先清空所有轴的显示
for ax = all_axes
    xticklabels(ax, {}); 
    xlabel(ax, ''); 
end

% --- 🌟 修复一：使用 MATLAB 原生 auto 和 xtickformat 彻底根治日期吞字 Bug ---
% 1. 上图坐标恢复
xticklabels(ax_drv2, 'auto');
xtickformat(ax_drv2, 'MM-dd');

% % 2. 下图坐标恢复
% if length(valid_axes) >= 5 
%     xticklabels(ax_stations(5), 'auto'); 
%     xtickformat(ax_stations(5), 'MM-dd');
%     xlabel(ax_stations(5), 'Timeline of May (Days)', 'FontWeight', 'bold');
% end
% if length(valid_axes) >= 6 
%     xticklabels(ax_stations(6), 'auto'); 
%     xtickformat(ax_stations(6), 'MM-dd');
%     xlabel(ax_stations(6), 'Timeline of May (Days)', 'FontWeight', 'bold');
% end
% 我们自己准备好纯字符串标签
tick_str = {'05-01', '05-07', '05-13', '05-19', '05-25', '05-31'};

% 1. 上图坐标恢复
xticklabels(ax_drv2, tick_str);

% 2. 下图坐标恢复
if length(valid_axes) >= 5 
    xticklabels(ax_stations(5), tick_str); 
    xlabel(ax_stations(5), 'Timeline of May (Days)', 'FontWeight', 'bold');
end
if length(valid_axes) >= 6 
    xticklabels(ax_stations(6), tick_str); 
    xlabel(ax_stations(6), 'Timeline of May (Days)', 'FontWeight', 'bold');
end

h_dummy1 = plot(ax_drv2, NaT, NaN, '-', 'Color', [0.85 0.2 0.2], 'LineWidth', 1.8);
h_dummy2 = plot(ax_drv2, NaT, NaN, '-', 'Color', [0.15 0.45 0.75], 'LineWidth', 1.8);

lg = legend(ax_drv2, [h_dummy1, h_dummy2], {' STEC_{CCL}', 'STEC_{GIM}'}, ...
    'Orientation', 'horizontal', 'FontName', FONT_NAME, 'FontSize', 12, 'Box', 'off','Position',[0.393030303030303 0.635087719298245 0.213939393939394 0.0308771929824562]);

% 强制 MATLAB 把此时此刻的画布直接渲染到屏幕上！
drawnow; 

% 此时图例已有实际宽度 (lg.Position(3) 不再是 0)，精准计算中心位置
lg.Units = 'normalized';
% lg.Position(1) = 0.5 - lg.Position(3)/2; 
% lg.Position(2) = pos_drv2(2) - gap_mid/2 - lg.Position(4)/2; 

% 统一所有坐标轴的字体
set(all_axes, 'FontName', FONT_NAME, 'FontSize', 11, 'LineWidth', 1.2, 'TickDir', 'in');

fprintf('🎉 修复完成！底部日期和正中图例已完美固定，不会再消失了！\n');

% % ================
% % % 7. 高清保存模块 (基于您的原始代码增强)
% % % % ==========================================
% save_dir = "D:\study\tec\修改意见\mat\成果图";
% if ~exist(save_dir, 'dir'); mkdir(save_dir); end
% save_name = fullfile(save_dir, 'fig2.png'); % 改了个名字避免覆盖 fig9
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