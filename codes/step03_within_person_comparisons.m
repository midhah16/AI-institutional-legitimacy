%% step03_within_person_comparisons.m
% ATP Wave 152
% Step 3: Within-person comparison of institutional AI expectations
%
% This script:
%   1. Compares weighted positive, negative, and not-sure percentages.
%   2. Calculates paired percentage-point differences.
%   3. Produces approximate confidence intervals and p-values.
%   4. Applies Holm correction for multiple comparisons.
%   5. Calculates weighted Spearman correlations.
%   6. Identifies common cross-institution response profiles.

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

%% Load cleaned cohort

loadedData = load(cleanDataFile, "cohort");
cohort = loadedData.cohort;

fprintf("\nCleaned cohort loaded successfully.\n");
fprintf("Eligible respondents: %d\n", height(cohort));

assert(height(cohort) == 2701, ...
    "Expected 2,701 Form 1 respondents.");

weights = cohort.WEIGHT_W152;

%% Define outcomes

outcomeVariables = [
    "Elections_Impact4"
    "Economy_Impact4"
    "Justice_Impact4"
];

originalVariables = [
    "AIFUTRIMPCT_c_W152"
    "AIFUTRIMPCT_d_W152"
    "AIFUTRIMPCT_e_W152"
];

outcomeNames = [
    "Elections"
    "Economy"
    "Criminal justice"
];

%% Define pairwise comparisons

comparisonA = [
    1
    1
    2
];

comparisonB = [
    2
    3
    3
];

comparisonNames = [
    "Elections versus economy"
    "Elections versus criminal justice"
    "Economy versus criminal justice"
];

%% Define focal response categories

categoryCodes = [
    1
    3
    4
];

categoryNames = [
    "Positive"
    "Negative"
    "Not sure"
];

%% Conduct weighted paired comparisons

pairedResults = table();

for categoryIndex = 1:numel(categoryCodes)

    currentCode = categoryCodes(categoryIndex);
    currentCategory = categoryNames(categoryIndex);

    for comparisonIndex = 1:numel(comparisonNames)

        indexA = comparisonA(comparisonIndex);
        indexB = comparisonB(comparisonIndex);

        variableA = outcomeVariables(indexA);
        variableB = outcomeVariables(indexB);

        result = weightedPairedDifference( ...
            cohort.(variableA), ...
            cohort.(variableB), ...
            weights, ...
            currentCode);

        currentRow = table( ...
            comparisonNames(comparisonIndex), ...
            outcomeNames(indexA), ...
            outcomeNames(indexB), ...
            currentCategory, ...
            currentCode, ...
            result.ValidPairedN, ...
            result.KishEffectiveN, ...
            result.PercentA, ...
            result.PercentB, ...
            result.DifferenceAminusB, ...
            result.StandardError, ...
            result.LowerCI, ...
            result.UpperCI, ...
            result.ZStatistic, ...
            result.PValue, ...
            'VariableNames', { ...
                'Comparison', ...
                'Institution_A', ...
                'Institution_B', ...
                'Response_Category', ...
                'Category_Code', ...
                'Valid_Paired_N', ...
                'Kish_Effective_N', ...
                'Weighted_Percent_A', ...
                'Weighted_Percent_B', ...
                'Difference_A_Minus_B', ...
                'Approx_SE', ...
                'Approx_95CI_Lower', ...
                'Approx_95CI_Upper', ...
                'Z_Statistic', ...
                'Unadjusted_P'});

        pairedResults = [pairedResults; currentRow];

    end
end

%% Apply Holm correction within each response category

pairedResults.Holm_Adjusted_P = NaN(height(pairedResults), 1);

for categoryIndex = 1:numel(categoryNames)

    selectedRows = ...
        pairedResults.Response_Category == categoryNames(categoryIndex);

    adjustedP = holmCorrection( ...
        pairedResults.Unadjusted_P(selectedRows));

    pairedResults.Holm_Adjusted_P(selectedRows) = adjustedP;

end

pairedResults.Significant_After_Holm = ...
    pairedResults.Holm_Adjusted_P < 0.05;

%% Calculate weighted Spearman correlations

correlationMatrix = eye(numel(originalVariables));
pairwiseNMatrix = zeros(numel(originalVariables));
effectiveNMatrix = zeros(numel(originalVariables));

for i = 1:numel(originalVariables)

    pairwiseNMatrix(i, i) = ...
        sum(~ismissing(cohort.(originalVariables(i))));

    effectiveNMatrix(i, i) = pairwiseNMatrix(i, i);

    for j = i+1:numel(originalVariables)

        x = cohort.(originalVariables(i));
        y = cohort.(originalVariables(j));

        % Code 6 means "not sure" and is not part of the
        % positive-to-negative ordinal continuum.
        validIndicator = ...
            ~ismissing(x) & ...
            ~ismissing(y) & ...
            x >= 1 & x <= 5 & ...
            y >= 1 & y <= 5 & ...
            isfinite(weights) & ...
            weights > 0;

        validX = x(validIndicator);
        validY = y(validIndicator);
        validWeights = weights(validIndicator);

        rankX = averageRanks(validX);
        rankY = averageRanks(validY);

        weightedRho = weightedCorrelation( ...
            rankX, rankY, validWeights);

        correlationMatrix(i, j) = weightedRho;
        correlationMatrix(j, i) = weightedRho;

        pairwiseNMatrix(i, j) = sum(validIndicator);
        pairwiseNMatrix(j, i) = sum(validIndicator);

        effectiveN = ...
            (sum(validWeights)^2) / sum(validWeights.^2);

        effectiveNMatrix(i, j) = effectiveN;
        effectiveNMatrix(j, i) = effectiveN;

    end
end

correlationTable = array2table( ...
    correlationMatrix, ...
    'VariableNames', { ...
        'Elections', ...
        'Economy', ...
        'Criminal_Justice'});

correlationTable.Outcome = outcomeNames;
correlationTable = movevars( ...
    correlationTable, "Outcome", "Before", 1);

pairwiseNTable = array2table( ...
    pairwiseNMatrix, ...
    'VariableNames', { ...
        'Elections', ...
        'Economy', ...
        'Criminal_Justice'});

pairwiseNTable.Outcome = outcomeNames;
pairwiseNTable = movevars( ...
    pairwiseNTable, "Outcome", "Before", 1);

effectiveNTable = array2table( ...
    effectiveNMatrix, ...
    'VariableNames', { ...
        'Elections', ...
        'Economy', ...
        'Criminal_Justice'});

effectiveNTable.Outcome = outcomeNames;
effectiveNTable = movevars( ...
    effectiveNTable, "Outcome", "Before", 1);

%% Create cross-institution response profiles

elections = cohort.Elections_Impact4;
economy = cohort.Economy_Impact4;
justice = cohort.Justice_Impact4;

completeOutcomeIndicator = ...
    ~ismissing(elections) & ...
    ~ismissing(economy) & ...
    ~ismissing(justice) & ...
    ~ismissing(weights) & ...
    weights > 0;

profileElections = elections(completeOutcomeIndicator);
profileEconomy = economy(completeOutcomeIndicator);
profileJustice = justice(completeOutcomeIndicator);
profileWeights = weights(completeOutcomeIndicator);

profileCode = ...
    string(profileElections) + "-" + ...
    string(profileEconomy) + "-" + ...
    string(profileJustice);

[uniqueProfileCodes, ~, profileGroup] = unique(profileCode);

profileUnweightedN = accumarray(profileGroup, 1);
profileWeightedSum = accumarray(profileGroup, profileWeights);

profileWeightedPercent = ...
    100 * profileWeightedSum / sum(profileWeights);

profileDescription = strings(numel(uniqueProfileCodes), 1);

for i = 1:numel(uniqueProfileCodes)

    parts = split(uniqueProfileCodes(i), "-");
    numericParts = double(parts);

    profileDescription(i) = ...
        impactLabel(numericParts(1)) + " / " + ...
        impactLabel(numericParts(2)) + " / " + ...
        impactLabel(numericParts(3));

end

profileTable = table( ...
    uniqueProfileCodes, ...
    profileDescription, ...
    profileUnweightedN, ...
    profileWeightedSum, ...
    profileWeightedPercent, ...
    'VariableNames', { ...
        'Profile_Code', ...
        'Elections_Economy_Justice_Profile', ...
        'Unweighted_N', ...
        'Weighted_Sum', ...
        'Weighted_Percent'});

profileTable = sortrows( ...
    profileTable, ...
    "Weighted_Percent", ...
    "descend");

%% Create broad consistency groups

allPositive = ...
    profileElections == 1 & ...
    profileEconomy == 1 & ...
    profileJustice == 1;

allMixed = ...
    profileElections == 2 & ...
    profileEconomy == 2 & ...
    profileJustice == 2;

allNegative = ...
    profileElections == 3 & ...
    profileEconomy == 3 & ...
    profileJustice == 3;

allNotSure = ...
    profileElections == 4 & ...
    profileEconomy == 4 & ...
    profileJustice == 4;

mixedPattern = ...
    ~(allPositive | allMixed | allNegative | allNotSure);

broadGroupLabels = [
    "Consistently positive"
    "Consistently mixed"
    "Consistently negative"
    "Consistently not sure"
    "Different responses across institutions"
];

broadIndicators = [
    allPositive, ...
    allMixed, ...
    allNegative, ...
    allNotSure, ...
    mixedPattern
];

broadUnweightedN = sum(broadIndicators, 1)';
broadWeightedSum = zeros(numel(broadGroupLabels), 1);
broadWeightedPercent = zeros(numel(broadGroupLabels), 1);

for i = 1:numel(broadGroupLabels)

    broadWeightedSum(i) = ...
        sum(profileWeights(broadIndicators(:, i)));

    broadWeightedPercent(i) = ...
        100 * broadWeightedSum(i) / sum(profileWeights);

end

consistencyTable = table( ...
    broadGroupLabels, ...
    broadUnweightedN, ...
    broadWeightedSum, ...
    broadWeightedPercent, ...
    'VariableNames', { ...
        'Response_Profile', ...
        'Unweighted_N', ...
        'Weighted_Sum', ...
        'Weighted_Percent'});

%% Display results

disp(" ");
disp("Weighted paired comparisons:");
disp(pairedResults);

disp(" ");
disp("Weighted Spearman correlations:");
disp(correlationTable);

disp(" ");
disp("Broad response consistency:");
disp(consistencyTable);

disp(" ");
disp("Ten most common detailed profiles:");
disp(profileTable(1:min(10, height(profileTable)), :));

%% Export CSV files

pairedCsv = fullfile(outputFolder, ...
    "Step03_Paired_Institutional_Comparisons.csv");

correlationCsv = fullfile(outputFolder, ...
    "Step03_Weighted_Spearman_Correlations.csv");

consistencyCsv = fullfile(outputFolder, ...
    "Step03_Response_Consistency.csv");

profilesCsv = fullfile(outputFolder, ...
    "Step03_Detailed_Response_Profiles.csv");

writetable(pairedResults, pairedCsv);
writetable(correlationTable, correlationCsv);
writetable(consistencyTable, consistencyCsv);
writetable(profileTable, profilesCsv);

%% Export Excel workbook

excelOutput = fullfile(outputFolder, ...
    "Step03_Within_Person_Institutional_Comparisons.xlsx");

if isfile(excelOutput)
    delete(excelOutput);
end

writetable(pairedResults, excelOutput, ...
    "Sheet", "Paired Comparisons");

writetable(correlationTable, excelOutput, ...
    "Sheet", "Correlations");

writetable(pairwiseNTable, excelOutput, ...
    "Sheet", "Correlation N");

writetable(effectiveNTable, excelOutput, ...
    "Sheet", "Effective N");

writetable(consistencyTable, excelOutput, ...
    "Sheet", "Consistency");

writetable(profileTable, excelOutput, ...
    "Sheet", "Detailed Profiles");

%% Create consistency-profile figure

figureFilePng = fullfile(outputFolder, ...
    "Step03_Response_Consistency.png");

figureFilePdf = fullfile(outputFolder, ...
    "Step03_Response_Consistency.pdf");

fig = figure( ...
    "Color", "white", ...
    "Position", [100, 100, 1100, 650]);

barh( ...
    categorical( ...
        broadGroupLabels, ...
        flip(broadGroupLabels)), ...
    broadWeightedPercent, ...
    "FaceColor", [0.18, 0.43, 0.58]);

xlabel("Weighted percentage");
ylabel("");

title({ ...
    "Consistency of Expectations about AI", ...
    "across Elections, the Economy, and Criminal Justice"});

set(gca, ...
    "FontName", "Arial", ...
    "FontSize", 11, ...
    "Box", "off", ...
    "TickDir", "out");

grid on;
ax = gca;
ax.XGrid = "on";
ax.YGrid = "off";
ax.GridAlpha = 0.15;

for i = 1:numel(broadWeightedPercent)

    text( ...
        broadWeightedPercent(i) + 0.3, ...
        i, ...
        sprintf("%.1f%%", broadWeightedPercent(i)), ...
        "VerticalAlignment", "middle", ...
        "FontName", "Arial", ...
        "FontSize", 10);

end

exportgraphics(fig, figureFilePng, "Resolution", 300);
exportgraphics(fig, figureFilePdf, "ContentType", "vector");

fprintf("\nStep 3 completed successfully.\n");
fprintf("Results were saved in:\n%s\n", outputFolder);

%% Local functions

function result = weightedPairedDifference( ...
    outcomeA, outcomeB, weights, categoryCode)

    validIndicator = ...
        ~ismissing(outcomeA) & ...
        ~ismissing(outcomeB) & ...
        ~ismissing(weights) & ...
        isfinite(weights) & ...
        weights > 0;

    a = outcomeA(validIndicator);
    b = outcomeB(validIndicator);
    w = weights(validIndicator);

    indicatorA = double(a == categoryCode);
    indicatorB = double(b == categoryCode);

    pairedDifference = indicatorA - indicatorB;

    normalizedWeights = w / sum(w);

    proportionA = sum(normalizedWeights .* indicatorA);
    proportionB = sum(normalizedWeights .* indicatorB);
    difference = sum(normalizedWeights .* pairedDifference);

    varianceDifference = sum( ...
        normalizedWeights.^2 .* ...
        (pairedDifference - difference).^2);

    standardError = sqrt(varianceDifference);

    if standardError > 0
        zStatistic = difference / standardError;
        pValue = erfc(abs(zStatistic) / sqrt(2));
    else
        zStatistic = NaN;
        pValue = NaN;
    end

    result.ValidPairedN = sum(validIndicator);

    result.KishEffectiveN = ...
        (sum(w)^2) / sum(w.^2);

    result.PercentA = 100 * proportionA;
    result.PercentB = 100 * proportionB;
    result.DifferenceAminusB = 100 * difference;
    result.StandardError = 100 * standardError;

    result.LowerCI = ...
        100 * (difference - 1.96 * standardError);

    result.UpperCI = ...
        100 * (difference + 1.96 * standardError);

    result.ZStatistic = zStatistic;
    result.PValue = pValue;

end

function adjustedP = holmCorrection(pValues)

    numberTests = numel(pValues);

    [sortedP, sortIndex] = sort(pValues);
    adjustedSortedP = zeros(numberTests, 1);

    runningMaximum = 0;

    for i = 1:numberTests

        currentAdjustedP = ...
            (numberTests - i + 1) * sortedP(i);

        runningMaximum = max( ...
            runningMaximum, currentAdjustedP);

        adjustedSortedP(i) = min(1, runningMaximum);

    end

    adjustedP = zeros(numberTests, 1);
    adjustedP(sortIndex) = adjustedSortedP;

end

function ranks = averageRanks(values)

    [sortedValues, sortIndex] = sort(values);

    ranksSorted = zeros(size(sortedValues));
    numberValues = numel(sortedValues);

    startIndex = 1;

    while startIndex <= numberValues

        endIndex = startIndex;

        while endIndex < numberValues && ...
                sortedValues(endIndex + 1) == ...
                sortedValues(startIndex)

            endIndex = endIndex + 1;

        end

        averageRank = mean(startIndex:endIndex);
        ranksSorted(startIndex:endIndex) = averageRank;

        startIndex = endIndex + 1;

    end

    ranks = zeros(size(values));
    ranks(sortIndex) = ranksSorted;

end

function correlationValue = weightedCorrelation(x, y, weights)

    normalizedWeights = weights / sum(weights);

    meanX = sum(normalizedWeights .* x);
    meanY = sum(normalizedWeights .* y);

    centeredX = x - meanX;
    centeredY = y - meanY;

    covarianceXY = sum( ...
        normalizedWeights .* centeredX .* centeredY);

    varianceX = sum( ...
        normalizedWeights .* centeredX.^2);

    varianceY = sum( ...
        normalizedWeights .* centeredY.^2);

    correlationValue = ...
        covarianceXY / sqrt(varianceX * varianceY);

end

function label = impactLabel(code)

    switch code
        case 1
            label = "Positive";
        case 2
            label = "Mixed";
        case 3
            label = "Negative";
        case 4
            label = "Not sure";
        otherwise
            label = "Unknown";
    end

end