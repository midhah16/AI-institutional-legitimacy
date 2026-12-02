%% step02_weighted_outcome_descriptives.m
% ATP Wave 152
% Step 2: Weighted descriptive analysis of institutional outcomes
%
% Outcomes:
%   1. Expected AI impact on elections
%   2. Expected AI impact on the economy
%   3. Expected AI impact on the criminal justice system
%
% Outputs:
%   1. Six-category weighted distribution
%   2. Four-category weighted distribution
%   3. Outcome sample-size summary
%   4. Excel workbook containing all descriptive tables
%   5. PNG and PDF comparison figures

clear;
clc;
close all;

%% Project paths

% Project root = parent of the folder containing this script (portable).
scriptFolder = string(fileparts(mfilename("fullpath")));
if strlength(scriptFolder) == 0, scriptFolder = string(pwd); end
projectRoot = string(fileparts(scriptFolder));
outputFolder = fullfile(projectRoot, "output");

cleanDataFile = fullfile(outputFolder, ...
    "ATP_W152_Form1_Cleaned_Cohort.mat");

assert(isfile(cleanDataFile), ...
    "Cleaned cohort file was not found: %s", cleanDataFile);

if ~isfolder(outputFolder)
    mkdir(outputFolder);
end

%% Load the cleaned cohort

loadedData = load(cleanDataFile, "cohort");
cohort = loadedData.cohort;

fprintf("\nCleaned Form 1 cohort loaded successfully.\n");
fprintf("Eligible respondents: %d\n", height(cohort));

assert(height(cohort) == 2701, ...
    "Expected 2,701 Form 1 respondents.");

%% Verify required variables

requiredVariables = [
    "AIFUTRIMPCT_c_W152"
    "AIFUTRIMPCT_d_W152"
    "AIFUTRIMPCT_e_W152"
    "Elections_Impact4"
    "Economy_Impact4"
    "Justice_Impact4"
    "WEIGHT_W152"
];

availableVariables = string(cohort.Properties.VariableNames);
missingVariables = setdiff(requiredVariables, availableVariables);

assert(isempty(missingVariables), ...
    "Required variables are missing: %s", ...
    strjoin(missingVariables, ", "));

%% Extract survey weights

weights = cohort.WEIGHT_W152;

assert(~any(ismissing(weights)), ...
    "Missing survey weights were found.");

assert(all(isfinite(weights)), ...
    "Non-finite survey weights were found.");

assert(all(weights > 0), ...
    "Survey weights must be positive.");

%% Define outcomes

originalOutcomeVariables = [
    "AIFUTRIMPCT_c_W152"
    "AIFUTRIMPCT_d_W152"
    "AIFUTRIMPCT_e_W152"
];

recodedOutcomeVariables = [
    "Elections_Impact4"
    "Economy_Impact4"
    "Justice_Impact4"
];

outcomeNames = [
    "Elections"
    "Economy"
    "Criminal justice"
];

%% Define original six-category scale

sixCategoryCodes = (1:6)';

sixCategoryLabels = [
    "Very positive"
    "Somewhat positive"
    "Equally positive and negative"
    "Somewhat negative"
    "Very negative"
    "Not sure"
];

%% Define recoded four-category scale

fourCategoryCodes = (1:4)';

fourCategoryLabels = [
    "Positive"
    "Mixed"
    "Negative"
    "Not sure"
];

%% Calculate original six-category weighted distributions

sixCategoryResults = table();

for i = 1:numel(originalOutcomeVariables)

    variableName = originalOutcomeVariables(i);
    outcomeName = outcomeNames(i);

    currentResult = weightedDistribution( ...
        cohort.(variableName), ...
        weights, ...
        sixCategoryCodes, ...
        sixCategoryLabels, ...
        outcomeName, ...
        "Original six-category");

    sixCategoryResults = [sixCategoryResults; currentResult];

end

%% Calculate recoded four-category weighted distributions

fourCategoryResults = table();

for i = 1:numel(recodedOutcomeVariables)

    variableName = recodedOutcomeVariables(i);
    outcomeName = outcomeNames(i);

    currentResult = weightedDistribution( ...
        cohort.(variableName), ...
        weights, ...
        fourCategoryCodes, ...
        fourCategoryLabels, ...
        outcomeName, ...
        "Recoded four-category");

    fourCategoryResults = [fourCategoryResults; currentResult];

end

%% Create outcome-level sample summary

numberOutcomes = numel(originalOutcomeVariables);

eligibleN = repmat(height(cohort), numberOutcomes, 1);
validN = zeros(numberOutcomes, 1);
missingN = zeros(numberOutcomes, 1);
missingPercent = zeros(numberOutcomes, 1);
weightSum = zeros(numberOutcomes, 1);
effectiveSampleSize = zeros(numberOutcomes, 1);

for i = 1:numberOutcomes

    variableName = originalOutcomeVariables(i);
    values = cohort.(variableName);

    validIndicator = ~ismissing(values);

    validN(i) = sum(validIndicator);
    missingN(i) = sum(~validIndicator);
    missingPercent(i) = 100 * missingN(i) / height(cohort);

    validWeights = weights(validIndicator);

    weightSum(i) = sum(validWeights);

    effectiveSampleSize(i) = ...
        (sum(validWeights)^2) / sum(validWeights.^2);

end

sampleSummary = table( ...
    outcomeNames, ...
    eligibleN, ...
    validN, ...
    missingN, ...
    missingPercent, ...
    weightSum, ...
    effectiveSampleSize, ...
    'VariableNames', { ...
        'Outcome', ...
        'Eligible_N', ...
        'Valid_N', ...
        'Missing_N', ...
        'Missing_Percent', ...
        'Sum_of_Weights', ...
        'Kish_Effective_N'});

%% Verify weighted percentages sum to 100

for i = 1:numberOutcomes

    outcomeName = outcomeNames(i);

    sixRows = sixCategoryResults.Outcome == outcomeName;
    fourRows = fourCategoryResults.Outcome == outcomeName;

    sixTotal = sum(sixCategoryResults.Weighted_Percent(sixRows));
    fourTotal = sum(fourCategoryResults.Weighted_Percent(fourRows));

    assert(abs(sixTotal - 100) < 0.01, ...
        "Six-category percentages do not sum to 100 for %s.", ...
        outcomeName);

    assert(abs(fourTotal - 100) < 0.01, ...
        "Four-category percentages do not sum to 100 for %s.", ...
        outcomeName);

end

fprintf("\nAll weighted percentages sum to 100 percent.\n");

%% Display results

disp(" ");
disp("Outcome sample summary:");
disp(sampleSummary);

disp(" ");
disp("Weighted six-category results:");
disp(sixCategoryResults);

disp(" ");
disp("Weighted four-category results:");
disp(fourCategoryResults);

%% Create a compact comparison table

comparisonMatrix = zeros(numberOutcomes, numel(fourCategoryCodes));

for i = 1:numberOutcomes

    outcomeName = outcomeNames(i);

    for j = 1:numel(fourCategoryCodes)

        selectedRow = ...
            fourCategoryResults.Outcome == outcomeName & ...
            fourCategoryResults.Category_Code == fourCategoryCodes(j);

        comparisonMatrix(i, j) = ...
            fourCategoryResults.Weighted_Percent(selectedRow);

    end

end

comparisonTable = array2table( ...
    comparisonMatrix, ...
    'VariableNames', { ...
        'Positive_Percent', ...
        'Mixed_Percent', ...
        'Negative_Percent', ...
        'Not_Sure_Percent'});

comparisonTable.Outcome = outcomeNames;

comparisonTable = movevars( ...
    comparisonTable, ...
    "Outcome", ...
    "Before", ...
    "Positive_Percent");

disp(" ");
disp("Institutional comparison table:");
disp(comparisonTable);

%% Export descriptive tables to CSV

sixCategoryCsv = fullfile(outputFolder, ...
    "Step02_Six_Category_Weighted_Distribution.csv");

fourCategoryCsv = fullfile(outputFolder, ...
    "Step02_Four_Category_Weighted_Distribution.csv");

sampleSummaryCsv = fullfile(outputFolder, ...
    "Step02_Outcome_Sample_Summary.csv");

comparisonCsv = fullfile(outputFolder, ...
    "Step02_Institutional_Comparison.csv");

writetable(sixCategoryResults, sixCategoryCsv);
writetable(fourCategoryResults, fourCategoryCsv);
writetable(sampleSummary, sampleSummaryCsv);
writetable(comparisonTable, comparisonCsv);

%% Export all tables to one Excel workbook

excelOutput = fullfile(outputFolder, ...
    "Step02_Weighted_Outcome_Descriptives.xlsx");

if isfile(excelOutput)
    delete(excelOutput);
end

writetable(sampleSummary, excelOutput, ...
    "Sheet", "Sample Summary");

writetable(sixCategoryResults, excelOutput, ...
    "Sheet", "Six Category");

writetable(fourCategoryResults, excelOutput, ...
    "Sheet", "Four Category");

writetable(comparisonTable, excelOutput, ...
    "Sheet", "Comparison");

%% Create a 100 percent stacked bar chart

figureFilePng = fullfile(outputFolder, ...
    "Step02_AI_Institutional_Expectations.png");

figureFilePdf = fullfile(outputFolder, ...
    "Step02_AI_Institutional_Expectations.pdf");

fig1 = figure( ...
    "Color", "white", ...
    "Position", [100, 100, 1150, 650]);

barHandle = bar(comparisonMatrix, "stacked");

barHandle(1).FaceColor = [0.20, 0.60, 0.36];
barHandle(2).FaceColor = [0.85, 0.70, 0.25];
barHandle(3).FaceColor = [0.76, 0.25, 0.25];
barHandle(4).FaceColor = [0.55, 0.58, 0.62];

ylim([0, 100]);
yticks(0:10:100);

ylabel("Weighted percentage");
xlabel("Institutional area");

title({ ...
    "Expected Impact of Artificial Intelligence", ...
    "on Major U.S. Institutions over the Next 20 Years"});

set(gca, ...
    "XTick", 1:numberOutcomes, ...
    "XTickLabel", outcomeNames, ...
    "FontName", "Arial", ...
    "FontSize", 12, ...
    "LineWidth", 1, ...
    "Box", "off", ...
    "TickDir", "out");

legend( ...
    fourCategoryLabels, ...
    "Location", "southoutside", ...
    "Orientation", "horizontal", ...
    "Box", "off");

grid on;
ax = gca;
ax.YGrid = "on";
ax.XGrid = "off";
ax.GridAlpha = 0.15;

% Add percentage labels inside sufficiently large segments.
for i = 1:numberOutcomes

    cumulativePercent = 0;

    for j = 1:numel(fourCategoryCodes)

        currentPercent = comparisonMatrix(i, j);
        labelPosition = cumulativePercent + currentPercent / 2;

        if currentPercent >= 5
            text( ...
                i, ...
                labelPosition, ...
                sprintf("%.1f%%", currentPercent), ...
                "HorizontalAlignment", "center", ...
                "VerticalAlignment", "middle", ...
                "FontName", "Arial", ...
                "FontSize", 10, ...
                "FontWeight", "bold", ...
                "Color", "white");
        end

        cumulativePercent = cumulativePercent + currentPercent;

    end
end

exportgraphics(fig1, figureFilePng, "Resolution", 300);
exportgraphics(fig1, figureFilePdf, "ContentType", "vector");

%% Create original six-category comparison figure

sixCategoryMatrix = zeros( ...
    numberOutcomes, ...
    numel(sixCategoryCodes));

for i = 1:numberOutcomes

    outcomeName = outcomeNames(i);

    for j = 1:numel(sixCategoryCodes)

        selectedRow = ...
            sixCategoryResults.Outcome == outcomeName & ...
            sixCategoryResults.Category_Code == sixCategoryCodes(j);

        sixCategoryMatrix(i, j) = ...
            sixCategoryResults.Weighted_Percent(selectedRow);

    end

end

sixFigurePng = fullfile(outputFolder, ...
    "Step02_AI_Institutional_Expectations_Six_Category.png");

sixFigurePdf = fullfile(outputFolder, ...
    "Step02_AI_Institutional_Expectations_Six_Category.pdf");

fig2 = figure( ...
    "Color", "white", ...
    "Position", [150, 150, 1200, 700]);

sixBar = bar(sixCategoryMatrix, "grouped");

sixColors = [
    0.12, 0.47, 0.25
    0.38, 0.72, 0.45
    0.82, 0.70, 0.30
    0.87, 0.45, 0.32
    0.65, 0.12, 0.16
    0.55, 0.58, 0.62
];

for j = 1:numel(sixBar)
    sixBar(j).FaceColor = sixColors(j, :);
end

ylabel("Weighted percentage");
xlabel("Institutional area");

title({ ...
    "Detailed Expectations about Artificial Intelligence", ...
    "across Three U.S. Institutional Areas"});

set(gca, ...
    "XTick", 1:numberOutcomes, ...
    "XTickLabel", outcomeNames, ...
    "FontName", "Arial", ...
    "FontSize", 12, ...
    "LineWidth", 1, ...
    "Box", "off", ...
    "TickDir", "out");

legend( ...
    sixCategoryLabels, ...
    "Location", "southoutside", ...
    "Orientation", "horizontal", ...
    "NumColumns", 3, ...
    "Box", "off");

grid on;
ax = gca;
ax.YGrid = "on";
ax.XGrid = "off";
ax.GridAlpha = 0.15;

exportgraphics(fig2, sixFigurePng, "Resolution", 300);
exportgraphics(fig2, sixFigurePdf, "ContentType", "vector");

%% Completion message

fprintf("\nStep 2 completed successfully.\n");
fprintf("Weighted descriptive tables were saved in:\n%s\n", ...
    outputFolder);

fprintf("\nMain Excel output:\n%s\n", excelOutput);

fprintf("\nMain comparison figure:\n%s\n", figureFilePng);

%% Local function

function resultTable = weightedDistribution( ...
    outcome, weights, categoryCodes, categoryLabels, ...
    outcomeName, scaleName)

    validIndicator = ...
        ~ismissing(outcome) & ...
        ~ismissing(weights) & ...
        isfinite(weights) & ...
        weights > 0;

    validOutcome = outcome(validIndicator);
    validWeights = weights(validIndicator);

    totalUnweightedN = numel(validOutcome);
    totalWeight = sum(validWeights);

    kishEffectiveN = ...
        (sum(validWeights)^2) / sum(validWeights.^2);

    numberCategories = numel(categoryCodes);

    unweightedN = zeros(numberCategories, 1);
    weightedSum = zeros(numberCategories, 1);
    weightedPercent = zeros(numberCategories, 1);
    standardError = zeros(numberCategories, 1);
    lowerCI = zeros(numberCategories, 1);
    upperCI = zeros(numberCategories, 1);

    for j = 1:numberCategories

        selectedCategory = ...
            validOutcome == categoryCodes(j);

        unweightedN(j) = sum(selectedCategory);
        weightedSum(j) = sum(validWeights(selectedCategory));

        proportion = weightedSum(j) / totalWeight;
        weightedPercent(j) = 100 * proportion;

        % Approximate standard error using the Kish effective sample size.
        standardError(j) = ...
            sqrt(proportion * (1 - proportion) / kishEffectiveN);

        lowerCI(j) = max( ...
            0, ...
            100 * (proportion - 1.96 * standardError(j)));

        upperCI(j) = min( ...
            100, ...
            100 * (proportion + 1.96 * standardError(j)));

    end

    resultTable = table( ...
        repmat(string(outcomeName), numberCategories, 1), ...
        repmat(string(scaleName), numberCategories, 1), ...
        categoryCodes, ...
        categoryLabels, ...
        unweightedN, ...
        weightedSum, ...
        weightedPercent, ...
        100 * standardError, ...
        lowerCI, ...
        upperCI, ...
        repmat(totalUnweightedN, numberCategories, 1), ...
        repmat(kishEffectiveN, numberCategories, 1), ...
        'VariableNames', { ...
            'Outcome', ...
            'Scale', ...
            'Category_Code', ...
            'Category_Label', ...
            'Unweighted_N', ...
            'Weighted_Sum', ...
            'Weighted_Percent', ...
            'Approx_SE_Percent', ...
            'Approx_95CI_Lower', ...
            'Approx_95CI_Upper', ...
            'Valid_Outcome_N', ...
            'Kish_Effective_N'});

end