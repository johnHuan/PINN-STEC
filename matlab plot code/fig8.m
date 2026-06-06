% =========================================================================
% 🏛️ 6行4列全景图：全测站 vs 全步长 STEC 预测观测重叠对比图 (高阶排版版)
% =========================================================================
clear; clc; close all;
warning('off', 'all');

% =========================================================================
% 1. ⚙️ 全局路径与参数配置
% =========================================================================
% 存放 CSV 文件的基础目录 (请确保该目录下有 6 个站的 Predictions_XXX_PINN_DNN.csv)
base_dir = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\pinn_dnn_full\注意力\贝叶斯";

STATIONS = {'ABPO', 'GANP', 'KRGG', 'MAR7', 'NKLG', 'WUH2'};
STEPS = {'10steps', '30steps', '60steps', '120steps'};
STEP_TITLES = {'10 steps', '30 steps', '60 steps', '120 steps'};

% 目标展示日期（大磁暴日）
target_date = datetime(2024, 5, 10);

% =========================================================================
% 📐 🌟 【核心新增】子图位置与间距动态控制参数 (你可以自由微调这些数字)
% =========================================================================
margin_left   = 0.05;   % 整个大图左侧留白比例
margin_right  = 0.01;   % 整个大图右侧留白比例
margin_top    = 0.06;   % 整个大图顶部留白比例 (留给最上面的图例)
margin_bottom = 0.06;   % 整个大图底部留白比例 (留给最下面的横坐标)

h_gap = 0.007;          % 👈 左右子图之间的水平间距 (调小它可以让子图更宽)
v_gap = 0.010;          % 👈 上下子图之间的垂直间距 (调小它可以让子图更高)

% =========================================================================
% 2. 🎨 画布初始化
% =========================================================================
fig = figure('Position', [50, 50, 1550, 920], 'Color', 'w');
% fig = figure('Position', [10, 10, 1800, 1000], 'Color', 'w');

color_true = [0, 0.4470, 0.7410];     % 真实值：经典蓝
color_pred = [0.8500, 0.3250, 0.0980]; % 预测值：经典红

% 计算每个子图的标准基础宽高
n_rows = length(STATIONS);
n_cols = length(STEPS);
sub_width  = (1 - margin_left - margin_right - (n_cols - 1) * h_gap) / n_cols;
sub_height = (1 - margin_top - margin_bottom - (n_rows - 1) * v_gap) / n_rows;

fprintf('🎬 开始精准控制位置绘制 6x4 全景对比图...\n');

% =========================================================================
% 3. 🔄 双重外层大循环 (6个站 x 4个步长)
% =========================================================================
for i = 1:n_rows
    station_name = STATIONS{i};
    csv_file = fullfile(base_dir, sprintf('Predictions_%s_PINN_DNN.csv', station_name));
    
    if ~exist(csv_file, 'file')
        fprintf('⚠️ 找不到文件: %s，跳过该站...\n', csv_file);
        continue;
    end
    
    opts = detectImportOptions(csv_file);
    df = readtable(csv_file, opts);
    
    for j = 1:n_cols
        target_step = STEPS{j};
        
        time_col  = ['Time_', target_step];
        pred_col  = ['Pred_STEC_', target_step];
        true_col  = ['True_STEC_', target_step];
        
        df.(time_col) = datetime(df.(time_col));
        
        is_target_day = year(df.(time_col)) == year(target_date) & ...
                        month(df.(time_col)) == month(target_date) & ...
                        day(df.(time_col)) == day(target_date);
        df_day = df(is_target_day, :);
        
        % 断点清理逻辑
        is_true_nan = isnan(df_day.(true_col));
        df_day(is_true_nan, :) = [];
        
        unique_sats = unique(df_day.Sat);
        num_sats = length(unique_sats);
        
        % 🌟🌟🌟 【核心修改：计算子图在画布上的绝对像素坐标，放大子图】 🌟🌟🌟
        sub_left = margin_left + (j - 1) * (sub_width + h_gap);
        sub_bottom = 1 - margin_top - sub_height - (i - 1) * (sub_height + v_gap);
        
        % 创建独立坐标轴，替代死板的 subplot
        ax = axes('Position', [sub_left, sub_bottom, sub_width, sub_height]);
        hold(ax, 'on'); box(ax, 'on');
        
        % 动态计算该子图的 Y 轴上限
        if ~isempty(df_day)
            max_val = max([max(df_day.(pred_col)), max(df_day.(true_col))]);
            y_max = max(50, ceil(max_val/25)*25); 
        else
            y_max = 100;
        end
        
        % =================================================================
        % 4. 🛰️ 卫星内层循环 (精准连线)
        % =================================================================
        for s = 1:num_sats
            target_sat = unique_sats{s};
            sat_idx = strcmp(df_day.Sat, target_sat);
            sat_df = df_day(sat_idx, :);
            sat_df = sortrows(sat_df, time_col); 
            
            if isempty(sat_df), continue; end
            
            time_diffs = minutes(diff(sat_df.(time_col))); 
            gap_indices = find(time_diffs > 15);     
            
            start_idx = 1;
            for g = 1:length(gap_indices)
                end_idx = gap_indices(g);
                
                segment_time = sat_df.(time_col)(start_idx:end_idx);
                segment_pred = sat_df.(pred_col)(start_idx:end_idx);
                segment_true = sat_df.(true_col)(start_idx:end_idx);
                
                % 转换为当天从 0 到 24 的小时数值，彻底解决日期对象导致的乱码
                t_hours_true = hour(segment_time) + minute(segment_time)/60 + second(segment_time)/3600;
                
                plot(ax, t_hours_true, segment_true, '-', 'Color', [color_true, 0.7], 'LineWidth', 1.5);
                plot(ax, t_hours_true, segment_pred, '-', 'Color', color_pred, 'LineWidth', 1.0);
                
                start_idx = end_idx + 1;
            end
            
            segment_time = sat_df.(time_col)(start_idx:end);
            segment_pred = sat_df.(pred_col)(start_idx:end);
            segment_true = sat_df.(true_col)(start_idx:end);
            
            t_hours_true = hour(segment_time) + minute(segment_time)/60 + second(segment_time)/3600;
            
            plot(ax, t_hours_true, segment_true, '-', 'Color', [color_true, 0.7], 'LineWidth', 1.5);
            plot(ax, t_hours_true, segment_pred, '-', 'Color', color_pred, 'LineWidth', 1.0);
        end
        
        % =================================================================
        % 5. 📏 子图坐标轴规范化 (解决最右侧 24 刻度与乱码)
        % =================================================================
        % 🌟 强制将 X 轴范围锁定在 0 小时 到 24 小时
        % xlim(ax, [0, 24]);
        % ylim(ax, [0, y_max]);
        xlim(ax, [0, 24.5]);       % 👈 X轴原本到24，现在偷偷拉到24.5（24自然就往左挪了）
        ylim(ax, [-y_max*0.02, y_max]); % 👈 Y轴下限偷偷往下探2%，0自然就往上挪了
        
        % 规范化 X 轴刻度：每 6 小时一个刻度，末尾强制为 24
        xticks(ax, [0, 6, 12, 18, 24]);
        
        set(ax, 'FontName', 'Times New Roman', 'FontSize', 12, 'TickDir', 'in', 'LineWidth', 1.0);
        
        % 第一行子图加列顶步长标题
        if i == 1
            title(ax, STEP_TITLES{j}, 'FontName', 'Times New Roman', 'FontSize', 14, 'FontWeight', 'bold');
        end
        
        % 第一列子图加测站名字的 Y 轴标签
        if j == 1
            ylabel(ax, sprintf('%s\n(TECU)', station_name), 'FontName', 'Times New Roman', 'FontSize', 12, 'FontWeight', 'bold');
        else
            yticklabels(ax, {}); % 其余列隐藏 Y 轴数字，节省物理空间
        end
        
        % 最后一行子图显示规范的本地时间刻度（绝对不乱码）
        if i == n_rows
            xticklabels(ax, {'00', '06', '12', '18', '24'});
            xlabel(ax, 'Time (UTC) (Hours)', 'FontName', 'Times New Roman', 'FontSize', 14, 'FontWeight', 'bold');
        else
            xticklabels(ax, {}); % 其余行隐藏 X 轴刻度字
        end
    end
    fprintf('✅ %s 站绘制完毕。\n', station_name);
end

% =========================================================================
% 6. 🏆 全局图例配置 (精准置于画布最上方中央)
% =========================================================================
% 大标题已按照要求彻底去除 (不使用 sgtitle)
ax_dummy = axes('Position', [0, 0, 1, 1], 'Visible', 'off');
hold(ax_dummy, 'on');
h_true = plot(ax_dummy, NaN, NaN, '-', 'Color', color_true, 'LineWidth', 2.5);
h_pred = plot(ax_dummy, NaN, NaN, '-', 'Color', color_pred, 'LineWidth', 2.5);

% 图例放置在顶部中间 (north) 且背景透明
leg = legend(ax_dummy, [h_true, h_pred], {'Observed STEC', 'Predicted STEC'}, ...
    'Orientation', 'horizontal', 'Location', 'north');
set(leg, 'FontName', 'Times New Roman', 'FontSize', 12, 'Box', 'off');

% % 调整图例的绝对外边距位置，使其完美浮动在最顶部白边处
% leg.Position = [0.5 - leg.Position(3)/2, 1 - margin_top + 0.03, leg.Position(3), leg.Position(4)];
% 
% fprintf('\n🎉 大功告成！支持自由调距、消除乱码、右侧对齐 24 且子图放大的 6x4 时序对比大图已完美弹出。\n');


% 🌟 核心绝技 1：单独把图例里的线变粗（不影响子图里的线条）
% 动态获取图例中的所有线条对象，强行改变它们的 LineWidth
leg_lines = findobj(leg, 'Type', 'Line');
for k = 1:length(leg_lines)
    set(leg_lines(k), 'LineWidth', 4.); % 👈 3.5 是图例线的粗细，你可以改成 4.0 甚至更粗
end

% 🌟 核心绝技 2：单独把图例里的线变长
% 通过设置 ItemTokenSize 属性，直接控制图例图标（线条）的横向长度
% MATLAB 默认值通常是 [18 6]，我们将第一个参数改大即可让线变长
leg.ItemTokenSize = [80, 6]; % 👈 40 是图例线条的长度，默认通常是18。你可以改成 50 甚至 60

% 调整图例的绝对外边距位置，使其完美浮动在最顶部白边处
% （注意：因为线变长了，图例的总宽度 leg.Position(3) 会自适应变大，这里的数学对齐公式依然完美适用）



% ================
% % % 7. 高清保存模块 (基于您的原始代码增强)
% % % % ==========================================
% save_dir = "D:\study\tec\修改意见\mat\成果图";
% if ~exist(save_dir, 'dir'); mkdir(save_dir); end
% save_name = fullfile(save_dir, 'fig8.png'); 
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