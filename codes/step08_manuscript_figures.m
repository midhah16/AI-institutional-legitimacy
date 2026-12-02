%% STEP 08: PUBLICATION-READY MANUSCRIPT FIGURES
% Creates five black/gray/white figures as 600-dpi TIFF files.

clear; clc; close all;

% Project root = parent of the folder containing this script (portable).
scriptFolder = fileparts(mfilename('fullpath'));
if isempty(scriptFolder), scriptFolder = pwd; end
projectRoot = fileparts(scriptFolder);
sourceDir = fullfile(projectRoot, 'output');

% Optional output override used for portability/testing.
outputDir = getenv('PWE_OUTPUT_DIR');
if isempty(outputDir)
    outputDir = fullfile(sourceDir, 'manuscript_figures');
end
if ~isfolder(outputDir)
    mkdir(outputDir);
end

distFile = fullfile(sourceDir, 'Step02_Four_Category_Weighted_Distribution.csv');
profileFile = fullfile(sourceDir, 'Step03_Response_Consistency.csv');
predictionFile = fullfile(sourceDir, 'Step06_Adjusted_Negative_Probabilities.csv');

assert(isfile(distFile), 'Missing source file: %s', distFile);
assert(isfile(profileFile), 'Missing source file: %s', profileFile);
assert(isfile(predictionFile), 'Missing source file: %s', predictionFile);

D = readtable(distFile, 'TextType', 'string', 'VariableNamingRule', 'preserve');
R = readtable(profileFile, 'TextType', 'string', 'VariableNamingRule', 'preserve');
P = readtable(predictionFile, 'TextType', 'string', 'VariableNamingRule', 'preserve');

institutionOrder = ["Elections", "Economy", "Criminal justice"];
institutionLabels = {'Elections', 'Economy', 'Criminal justice'};
gray4 = [0.12 0.12 0.12; 0.42 0.42 0.42; 0.68 0.68 0.68; 0.92 0.92 0.92];
gray3 = [0.18 0.18 0.18; 0.52 0.52 0.52; 0.84 0.84 0.84];

set(groot, 'defaultAxesFontName', 'Arial');
set(groot, 'defaultAxesFontSize', 10);
set(groot, 'defaultAxesLineWidth', 0.8);
set(groot, 'defaultFigureColor', 'w');

%% Figure 1: Weighted institutional expectations
categoryOrder = ["Positive", "Mixed", "Negative", "Not sure"];
Y = nan(3, 4);
for i = 1:3
    for j = 1:4
        idx = D.Outcome == institutionOrder(i) & D.Category_Label == categoryOrder(j);
        Y(i,j) = D.Weighted_Percent(idx);
    end
end

f = newFigure();
b = barh(Y, 'stacked', 'BarWidth', 0.68);
for j = 1:4
    b(j).FaceColor = gray4(j,:);
    b(j).EdgeColor = 'k';
    b(j).LineWidth = 0.65;
end
set(gca, 'YTick', 1:3, 'YTickLabel', institutionLabels, 'YDir', 'reverse');
xlim([0 100]); xticks(0:20:100);
xlabel('Weighted respondents (%)');
legend(categoryOrder, 'Location', 'southoutside', 'Orientation', 'horizontal', 'Box', 'off');
box off; grid off;
for i = 1:3
    left = 0;
    for j = 1:4
        if Y(i,j) >= 7
            if j <= 2
                txtColor = 'w';
            else
                txtColor = 'k';
            end
            text(left + Y(i,j)/2, i, sprintf('%.1f', Y(i,j)), ...
                'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
                'Color', txtColor, 'FontSize', 8.5, 'FontWeight', 'bold');
        end
        left = left + Y(i,j);
    end
end
saveTiff(f, outputDir, 'Figure01_Weighted_Institutional_Expectations.tif');

%% Figure 2: Cross-institution response profiles
profileOrder = ["Consistently positive", "Consistently mixed", ...
    "Consistently negative", "Consistently not sure", ...
    "Different responses across institutions"];
profileLabels = {'Consistently positive', 'Consistently mixed', ...
    'Consistently negative', 'Consistently not sure', ...
    'Institutionally differentiated'};
profilePct = nan(5,1);
for i = 1:5
    idx = R.Response_Profile == profileOrder(i);
    profilePct(i) = R.Weighted_Percent(idx);
end

f = newFigure();
set(gca, 'Position', [0.31 0.18 0.65 0.76]);
b = barh(profilePct, 'FaceColor', [0.30 0.30 0.30], ...
    'EdgeColor', 'k', 'LineWidth', 0.7, 'BarWidth', 0.68);
set(gca, 'YTick', 1:5, 'YTickLabel', profileLabels, 'YDir', 'reverse');
xlim([0 65]); xticks(0:10:60);
xlabel('Weighted respondents (%)');
box off; grid off;
for i = 1:5
    text(profilePct(i) + 1.0, i, sprintf('%.1f', profilePct(i)), ...
        'VerticalAlignment', 'middle', 'FontSize', 9);
end
saveTiff(f, outputDir, 'Figure02_Response_Profiles.tif');

%% Figure 3: Adjusted negative expectation by personal benefit/harm
makePredictionFigure(P, 'PersonalBenefitHarm', ...
    ["Benefit more likely", "Not sure", "Harm more likely"], ...
    {'Benefit more likely', 'Not sure', 'Harm more likely'}, ...
    institutionOrder, institutionLabels, gray3, outputDir, ...
    'Figure03_Negative_By_Personal_Benefit_Harm.tif');

%% Figure 4: Adjusted negative expectation by concern/excitement
makePredictionFigure(P, 'ConcernExcitement', ...
    ["More excited than concerned", "Equally concerned and excited", ...
     "More concerned than excited"], ...
    {'More excited', 'Equally concerned/excited', 'More concerned'}, ...
    institutionOrder, institutionLabels, gray3, outputDir, ...
    'Figure04_Negative_By_Concern_Excitement.tif');

%% Figure 5: Adjusted negative expectation by party affiliation
makePredictionFigure(P, 'Party', ...
    ["Democrat or lean Democratic", "Republican or lean Republican"], ...
    {'Democrat/lean Democratic', 'Republican/lean Republican'}, ...
    institutionOrder, institutionLabels, gray3(1:2,:), outputDir, ...
    'Figure05_Negative_By_Party.tif');

fprintf('\nStep 8 completed successfully.\n');
fprintf('Five grayscale 600-dpi TIFF figures saved to:\n%s\n', outputDir);

%% Local functions
function f = newFigure()
    f = figure('Units', 'inches', 'Position', [1 1 7.2 4.6], ...
        'Color', 'w', 'Renderer', 'painters');
    axes('Position', [0.19 0.18 0.77 0.76]);
end

function makePredictionFigure(P, predictorName, categoryOrder, categoryLabels, ...
        institutionOrder, institutionLabels, colors, outputDir, fileName)
    nInst = numel(institutionOrder);
    nCat = numel(categoryOrder);
    Y = nan(nInst, nCat);
    for i = 1:nInst
        for j = 1:nCat
            idx = P.Outcome == institutionOrder(i) & ...
                P.Predictor_Variable == predictorName & ...
                P.Predictor_Category == categoryOrder(j);
            assert(nnz(idx) == 1, 'Expected one row for %s / %s / %s.', ...
                predictorName, institutionOrder(i), categoryOrder(j));
            Y(i,j) = P.Adjusted_Percent(idx);
        end
    end

    f = newFigure();
    b = bar(Y, 'grouped', 'BarWidth', 0.78);
    for j = 1:nCat
        b(j).FaceColor = colors(j,:);
        b(j).EdgeColor = 'k';
        b(j).LineWidth = 0.65;
    end
    set(gca, 'XTick', 1:nInst, 'XTickLabel', institutionLabels);
    ylim([0 70]); yticks(0:10:70);
    ylabel('Adjusted probability of a negative expectation (%)');
    legend(categoryLabels, 'Location', 'southoutside', ...
        'Orientation', 'horizontal', 'Box', 'off');
    box off; grid off;

    for j = 1:nCat
        x = b(j).XEndPoints;
        y = b(j).YEndPoints;
        for i = 1:nInst
            text(x(i), y(i) + 1.1, sprintf('%.1f', y(i)), ...
                'HorizontalAlignment', 'center', 'FontSize', 8);
        end
    end
    saveTiff(f, outputDir, fileName);
end

function saveTiff(f, outputDir, fileName)
    outputPath = fullfile(outputDir, fileName);
    set(f, 'PaperPositionMode', 'auto', 'InvertHardcopy', 'off');
    print(f, outputPath, '-dtiff', '-r600');
    close(f);
    fprintf('Saved: %s\n', outputPath);
end
