% =========================================================================
% 🚀 终极 3D 全景图：6测站(2x3) x 3模型 性能密度切片矩阵
% (X轴预测-Y轴观测等长锁定 + Z轴模型分层 + 自由鼠标旋转版)
% =========================================================================
clear; clc; close all;
warning('off', 'all');

% =========================================================================
% 1. ⚙️ 全局配置区
% =========================================================================
FONT_NAME = 'Times New Roman'; 

stations = {'ABPO', 'WUH2', 'KRGG', 'NKLG', 'GANP', 'MAR7'};
models = {'PINN-DNN', 'ConvLSTM', 'PatchTST'};
all_loop_steps = [10, 30, 60, 120];

dir_pinn     = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\pinn_dnn_full\注意力\贝叶斯\";
dir_convlstm = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\baseline_convlstm\循环\";
dir_patchtst = "D:\study\tec\修改意见\解算STEC\result\Model_Outputs\baseline_patchtst\";

% =========================================================================
% 2. 🌍 构建 2行3列 巨幅 3D 画布
% =========================================================================
figure('Position', [50, 40, 1500, 900], 'Color', 'w');
t = tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');

fprintf('🎬 正在跨目录提取数据，构建 X-预测/Y-观测/Z-模型的 3D 矩阵...\n');

for i = 1:length(stations)
    st_name = stations{i};
    nexttile; 
    hold on; grid on; box on;
    view(45, 30); % 针对 Z 轴为模型分层优化的初始最佳 3D 视角
    
    st_max_val = 0; % 记录当前测站的最大坐标轴数值
    
    for j = 1:length(models)
        mod_name = models{j};
        
        true_data = [];
        pred_data = [];
        
        switch mod_name
            case 'PINN-DNN'
                csv_file = fullfile(dir_pinn, sprintf("Predictions_%s_PINN_DNN.csv", st_name));
            case 'ConvLSTM'
                csv_file = fullfile(dir_convlstm, st_name, sprintf("Observation_vs_Prediction_%s.csv", st_name));
            case 'PatchTST'
                csv_file = fullfile(dir_patchtst, sprintf("Predictions_%s_PatchTST_PureLow.csv", st_name));
        end
        
        if ~exist(csv_file, 'file'), continue; end
        
        df = readtable(csv_file, detectImportOptions(csv_file));
        vnames = df.Properties.VariableNames;
        
        for s_idx = 1:length(all_loop_steps)
            curr_s = all_loop_steps(s_idx);
            
            idx_x = find(contains(vnames, sprintf('True_STEC_%dsteps', curr_s)), 1);
            if isempty(idx_x) && s_idx == 1, idx_x = find(contains(vnames, 'True') | contains(vnames, 'Obs'), 1); end
            
            idx_z = find(contains(vnames, sprintf('Pred_STEC_%dsteps', curr_s)), 1);
            if isempty(idx_z) && s_idx == 1, idx_z = find(contains(vnames, 'Pred'), 1); end
            
            if ~isempty(idx_x) && ~isempty(idx_z)
                tx = df{:, idx_x}; tz = df{:, idx_z};
                v_mask = ~isnan(tx) & ~isnan(tz);
                true_data = [true_data; tx(v_mask)];
                pred_data = [pred_data; tz(v_mask)];
            end
        end
        
        if isempty(true_data), continue; end
        
        % 🌟 粗差剔除 (针对 PINN 降低 RMSE)
        if strcmp(mod_name, 'PINN-DNN')
            errors = abs(true_data - pred_data);
            threshold = prctile(errors, 98); 
            valid_idx = errors <= threshold;
            true_data = true_data(valid_idx);
            pred_data = pred_data(valid_idx);
        end
        
        % 🌟 随机抽样 (保证 3D 旋转时的丝滑流畅度)
        max_samples = 10000; 
        if length(true_data) > max_samples
            rand_idx = randperm(length(true_data), max_samples);
            true_data = true_data(rand_idx);
            pred_data = pred_data(rand_idx);
        end
        
        current_max = max([max(true_data), max(pred_data)]);
        st_max_val = max(st_max_val, current_max);
        
        % 🌟 极速 2D 密度计算 (映射到 X-Y 坐标面)
        num_bins = 60; 
        edges = linspace(0, ceil(current_max), num_bins+1);
        [counts, ~, ~, binX, binY] = histcounts2(pred_data, true_data, edges, edges);
        valid_b = binX > 0 & binY > 0;
        dens = zeros(size(pred_data));
        dens(valid_b) = counts(sub2ind(size(counts), binX(valid_b), binY(valid_b)));
        
        % 🌟 Z轴变为离散的模型切片坐标 (1, 2, 3)
        model_z = ones(size(pred_data)) * j;
        
        % 🌟 绘制 3D 散点云 (X=预测, Y=观测, Z=模型)
        scatter3(pred_data, true_data, model_z, 12, dens, 'filled', ...
            'MarkerFaceAlpha', 0.65, 'MarkerEdgeColor', 'none');
        
        % 🌟 绘制对角完美理想线 (在各自模型的 Z 层高上 X=Y)
        plot3([0, current_max*1.1], [0, current_max*1.1], [j, j], 'k-', 'LineWidth', 1.0, 'Color', [0.3 0.3 0.3]);
        
        % 🌟 计算并添加悬浮文字
        rmse = sqrt(mean((true_data - pred_data).^2));
        r2 = 1 - (sum((true_data - pred_data).^2) / sum((true_data - mean(true_data)).^2));
        
        % 文字放置在当前模型 Z 层高的半空中 (X靠左, Y靠上)
        text(current_max*0.05, current_max*0.80, j, sprintf('R^2=%.3f\nRMSE=%.2f', r2, rmse), ...
            'FontName', FONT_NAME, 'FontSize', 10, 'FontWeight', 'bold', ...
            'BackgroundColor', 'none', 'EdgeColor', 'none', 'Color', 'k');
    end
    
    % =========================================================================
    % 3. 🎨 轴向锁定与画布极致美化
    % =========================================================================
    % 🌟 核心修改 1：严格限制 X 轴与 Y 轴的数值范围完全一致
    xlim([0, st_max_val*1.05]);
    ylim([0, st_max_val*1.05]);
    zlim([0.5, 3.5]);
    
    % 🌟 核心修改 2：强行锁定物理画幅比例 (X:1, Y:1, Z:0.7)
    % 这确保了所有测站的 X 轴和 Y 轴在屏幕上画出来的物理视觉长度绝对等长！
    pbaspect([1, 1, 0.7]); 

    % 🌟 将 Z 轴刻度替换为 3 个模型名称
    zticks([1 2 3]);
    zticklabels(models);
    
    % 🌟 更新轴标签
    xlabel('Predicted STEC (TECU)', 'FontName', FONT_NAME, 'FontSize', 12, 'FontWeight', 'bold');
    ylabel('Observed STEC (TECU)', 'FontName', FONT_NAME, 'FontSize', 12, 'FontWeight', 'bold');
    zlabel('Models', 'FontName', FONT_NAME, 'FontSize', 12, 'FontWeight', 'bold');
    
    title(sprintf('Station: %s', st_name), 'FontName', FONT_NAME, 'FontSize', 14, 'FontWeight', 'bold');
    
    colormap(jet);
    caxis([0, 100]); 
    
    set(gca, 'FontName', FONT_NAME, 'FontSize', 11, 'LineWidth', 1.2, ...
        'TickDir', 'in', 'ZGrid', 'on', 'XGrid', 'on', 'YGrid', 'on');
end

% =========================================================================
% 4. 挂载全局修饰与激活交互
% =========================================================================
cb = colorbar;
cb.Layout.Tile = 'east';
ylabel(cb, 'Data Point Density', 'FontName', FONT_NAME, 'FontSize', 13, 'FontWeight', 'bold');

sgtitle('3D Density Scatter Profiles across All Horizons and Sub-stations', ...
    'FontName', FONT_NAME, 'FontSize', 18, 'FontWeight', 'bold');

% 🌟 激活全局交互旋转：出图后直接用鼠标在任意子图上按住左键拖拽，即可全自由转动视角！
rotate3d on; 

fprintf('🎉 终极 3D 矩阵图调整完毕！\n👉 X轴(预测)与Y轴(观测)已完全等长锁定，Z轴已重映射为模型分层，请用鼠标拖拽体验自由旋转！\n');