
clear; clc; close all;
warning('off', 'all');
% =========================================================================
% 1. ⚙️ 全局配置区
% =========================================================================
FONT_NAME = 'Times New Roman';
stations = {'ABPO', 'WUH2', 'KRGG', 'NKLG', 'GANP', 'MAR7'};
base_dir = "D:\study\tec\修改意见\解算STEC\result\CCL\";
SAT_COL_NAME = 'Sat'; 
% =========================================================================
% 2. 🌍 提取残差：自适应松弛滤波 
% =========================================================================
fprintf('🎬 正在调整滤波窗口，的高斯钟形曲线...\n');
all_res_ccl = [];
all_res_gim = [];
trim_len = 10; 
for i = 1:length(stations)
    st_name = stations{i};
    csv_file = fullfile(base_dir, sprintf("%s_Final_31Days_Weather_CCL.csv", st_name));
    
    if ~exist(csv_file, 'file')
        continue;
    end
    
    opts = detectImportOptions(csv_file);
    df_st = readtable(csv_file, opts);
    unique_sats = unique(df_st.(SAT_COL_NAME));
    
    for s = 1:length(unique_sats)
        sat_id = unique_sats(s);
        idx = strcmp(string(df_st.(SAT_COL_NAME)), string(sat_id));
        
        sat_ccl = df_st.STEC_CCL(idx);
        sat_gim = df_st.STEC_GIM(idx);
        
        if length(sat_ccl) < (121 + 2 * trim_len)
            continue; 
        end
        

        sm_ccl = movmean(sat_ccl, 121, 'omitnan');
        

        sm_gim = movmean(sat_gim, 31, 'omitnan');
        
        res_ccl = sat_ccl - sm_ccl;
        res_gim = sat_gim - sm_gim;
        
        res_ccl = res_ccl(trim_len : end-trim_len);
        res_gim = res_gim(trim_len : end-trim_len);
        
        valid = ~isnan(res_ccl) & ~isnan(res_gim) & (abs(res_ccl) <= 2) & (abs(res_gim) <= 2);
        
        all_res_ccl = [all_res_ccl; res_ccl(valid)];
        all_res_gim = [all_res_gim; res_gim(valid)];
    end
end
if isempty(all_res_ccl)
    error('❌ 没有读取到数据！请检查路径或卫星列名！');
end
% =========================================================================
% 3. 📈 计算标准差 
% =========================================================================
std_ccl = std(all_res_ccl);
std_gim = std(all_res_gim);
% =========================================================================
% 4. 📉 计算概率密度与画布构建 
% =========================================================================
x_pdf = linspace(-1.5, 1.5, 500); 
pdf_ccl = ksdensity(all_res_ccl, x_pdf);
pdf_gim = ksdensity(all_res_gim, x_pdf);
figure('Position', [300, 200, 750, 550], 'Color', 'w');
hold on; box on; grid on;
bin_edges = -1.5:0.05:1.5; 
h1 = histogram(all_res_ccl, bin_edges, 'Normalization', 'pdf', ...
    'FaceColor', [0.85 0.2 0.2], 'FaceAlpha', 0.25, 'EdgeColor', 'none', ...
    'DisplayName', 'CCL Histogram');
h2 = histogram(all_res_gim, bin_edges, 'Normalization', 'pdf', ...
    'FaceColor', [0.15 0.45 0.75], 'FaceAlpha', 0.35, 'EdgeColor', 'none', ...
    'DisplayName', 'GIM Histogram');
p1 = plot(x_pdf, pdf_ccl, '-', 'Color', [0.85 0.2 0.2], 'LineWidth', 2.5, ...
    'DisplayName', 'CCL PDF Fit');
p2 = plot(x_pdf, pdf_gim, '-', 'Color', [0.15 0.45 0.75], 'LineWidth', 3.0, ...
    'DisplayName', 'GIM PDF Fit');
% =========================================================================
% 5. 🏷️ 标注、图例与动态统计数据锁死
% =========================================================================
xlim([-1.5, 1.5]); 
ylim([0, max([max(pdf_ccl), max(pdf_gim)]) * 1.15]); 
xlabel('STEC High-Frequency Residuals / Multipath Noise (TECU)', 'FontName', FONT_NAME, 'FontSize', 14, 'FontWeight', 'bold');
ylabel('Probability Density', 'FontName', FONT_NAME, 'FontSize', 14, 'FontWeight', 'bold');



% 🌟 图例位置修改为 'best'，不仅可以智能避开图形核心区域，也完全支持在图中手动点击并自由拖动
lg = legend([p1, p2], {'Localized Retrieval (STEC_{CCL})', 'Global Grid Product (STEC_{GIM})'}, ...
    'Location', 'best', 'FontName', FONT_NAME, 'FontSize', 12, 'Box', 'off', 'Position',[0.14525 0.817613636363636 0.347999999999999 0.10030303030303]);

stats_text = {
    sprintf('\\sigma_{CCL} = %.3f TECU', std_ccl), ...
    sprintf('\\sigma_{GIM} = %.3f TECU', std_gim)
};
text(-1.35, max(ylim)*0.65, stats_text, 'FontName', FONT_NAME, 'FontSize', 13, ...
    'BackgroundColor', [1 1 1 0.8], 'EdgeColor', [0.5 0.5 0.5], 'LineWidth', 1,'Position',[-1.3947247706422 15.6855625866545 0]);
set(gca, 'FontName', FONT_NAME, 'FontSize', 12, 'LineWidth', 1.2, 'TickDir', 'in');
hold off;
fprintf('🎉 绘图完成！\n');
% % ==========================================
% % 7. 高清保存模块 (基于您的原始代码增强)
% % ==========================================
% save_dir = "D:\study\tec\修改意见\mat\成果图";
% if ~exist(save_dir, 'dir'); mkdir(save_dir); end
% save_name = fullfile(save_dir, 'fig1.png'); % 改了个名字避免覆盖 fig9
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