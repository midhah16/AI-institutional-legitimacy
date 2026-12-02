%% 01_import_clean_validate.m
% Pew Research Center ATP Wave 152
% AI expectations: elections, economy, and criminal justice
%
% Purpose:
%   1. Import the master CSV.
%   2. Verify the expected structure.
%   3. Restrict the analysis to Form 1 respondents.
%   4. Convert non-substantive codes to missing values.
%   5. Create four-category analytical outcomes.
%   6. Save the cleaned cohort and a quality-control summary.

clear;
clc;
close all;

%% Project paths

% Project root = parent of the folder containing this script (portable).
scriptFolder = string(fileparts(mfilename("fullpath")));
if strlength(scriptFolder) == 0, scriptFolder = string(pwd); end
projectRoot = string(fileparts(scriptFolder));
dataFile = fullfile(projectRoot, ...
    "ATP_W152_AI_Elections_Economy_Justice_Master.csv");

codeFolder   = fullfile(projectRoot, "codes");
outputFolder = fullfile(projectRoot, "output");

if ~isfolder(codeFolder)
    mkdir(codeFolder);
end

if ~isfolder(outputFolder)
    mkdir(outputFolder);
end

assert(isfile(dataFile), ...
    "Master CSV was not found: %s", dataFile);

%% Define the final variables

idVariables = [
    "QKEY"
    "FORM_W152"
];

outcomeVariables = [
    "AIFUTRIMPCT_c_W152"   % Elections
    "AIFUTRIMPCT_d_W152"   % Economy
    "AIFUTRIMPCT_e_W152"   % Criminal justice
];

predictorVariables = [
    "AI_HEARD_W152"        % AI familiarity
    "USEAI_W152"           % Frequency of AI interaction
    "CNCEXC_W152"          % Concern versus excitement
    "PERSBENHRM_W152"      % Personal benefit versus harm
    "TRSTAIPRS_W152"       % Trust in AI for important decisions
    "F_AGECAT"             % Age
    "F_GENDER"             % Gender
    "F_EDUCCAT2"           % Education
    "F_RACETHNMOD"         % Race and ethnicity
    "F_INC_TIER2"          % Income
    "F_PARTYSUM_FINAL"     % Political affiliation
    "F_IDEO"               % Political ideology
];

weightVariable = "WEIGHT_W152";

requiredVariables = [
    idVariables
    outcomeVariables
    predictorVariables
    weightVariable
];

%% Import the master CSV

opts = detectImportOptions(dataFile, ...
    "VariableNamingRule", "preserve");

% Import QKEY as text so respondent identifiers are never rounded.
opts = setvartype(opts, "QKEY", "string");

masterData = readtable(dataFile, opts);

fprintf("\nATP Wave 152 master file imported successfully.\n");
fprintf("Master-file respondents: %d\n", height(masterData));
fprintf("Master-file columns: %d\n\n", width(masterData));

%% Verify required variables

availableVariables = string(masterData.Properties.VariableNames);
missingVariables = setdiff(requiredVariables, availableVariables);

assert(isempty(missingVariables), ...
    "Required variables are missing: %s", ...
    strjoin(missingVariables, ", "));

% Retain only the identifier, design, outcome, predictor, and weight fields.
analysisData = masterData(:, cellstr(requiredVariables));

%% Verify respondent identifiers

assert(~any(ismissing(analysisData.QKEY)), ...
    "Blank respondent identifiers were found.");

numberUniqueQKEY = numel(unique(analysisData.QKEY));

assert(numberUniqueQKEY == height(analysisData), ...
    "Duplicate respondent identifiers were found.");

fprintf("Unique respondent identifiers: %d\n", numberUniqueQKEY);

%% Verify form assignment

numberForm1 = sum(analysisData.FORM_W152 == 1);
numberForm2 = sum(analysisData.FORM_W152 == 2);

fprintf("Form 1 respondents: %d\n", numberForm1);
fprintf("Form 2 respondents: %d\n", numberForm2);

assert(numberForm1 == 2701, ...
    "Expected 2,701 Form 1 respondents, but found %d.", numberForm1);

assert(numberForm2 == 2709, ...
    "Expected 2,709 Form 2 respondents, but found %d.", numberForm2);

%% Select the final cohort

% The three institutional outcomes were asked only on Form 1.
cohort = analysisData(analysisData.FORM_W152 == 1, :);

assert(height(cohort) == 2701, ...
    "Final eligible cohort should contain 2,701 respondents.");

fprintf("\nEligible Form 1 cohort selected: N = %d\n", height(cohort));

%% Recode non-substantive responses as missing

% Code 99 represents refusal, web blank, or another documented
% non-substantive response for these variables.
code99Variables = [
    outcomeVariables
    "AI_HEARD_W152"
    "USEAI_W152"
    "CNCEXC_W152"
    "PERSBENHRM_W152"
    "TRSTAIPRS_W152"
    "F_AGECAT"
    "F_GENDER"
    "F_EDUCCAT2"
    "F_RACETHNMOD"
    "F_INC_TIER2"
    "F_IDEO"
];

for i = 1:numel(code99Variables)
    variableName = code99Variables(i);
    values = cohort.(variableName);
    values(values == 99) = NaN;
    cohort.(variableName) = values;
end

% For the consolidated party variable, code 9 means
% don't know, refused, or no partisan leaning.
partyValues = cohort.F_PARTYSUM_FINAL;
partyValues(partyValues == 9) = NaN;
cohort.F_PARTYSUM_FINAL = partyValues;

%% Verify the survey weights

weights = cohort.WEIGHT_W152;

assert(~any(ismissing(weights)), ...
    "Missing survey weights were found.");

assert(all(isfinite(weights)), ...
    "Non-finite survey weights were found.");

assert(all(weights > 0), ...
    "Zero or negative survey weights were found.");

fprintf("\nSurvey-weight checks passed.\n");
fprintf("Minimum weight: %.6f\n", min(weights));
fprintf("Maximum weight: %.6f\n", max(weights));
fprintf("Mean weight: %.6f\n", mean(weights));

%% Create four-category institutional outcomes

% Analytical coding:
%   1 = Positive   (original responses 1-2)
%   2 = Mixed      (original response 3)
%   3 = Negative   (original responses 4-5)
%   4 = Not sure   (original response 6)
% NaN = Refused or web blank

cohort.Elections_Impact4 = ...
    recodeInstitutionalImpact(cohort.AIFUTRIMPCT_c_W152);

cohort.Economy_Impact4 = ...
    recodeInstitutionalImpact(cohort.AIFUTRIMPCT_d_W152);

cohort.Justice_Impact4 = ...
    recodeInstitutionalImpact(cohort.AIFUTRIMPCT_e_W152);

%% Add readable categorical versions

impactLabels = [
    "Positive"
    "Mixed"
    "Negative"
    "Not sure"
];

cohort.Elections_Impact_Label = categorical( ...
    cohort.Elections_Impact4, 1:4, impactLabels);

cohort.Economy_Impact_Label = categorical( ...
    cohort.Economy_Impact4, 1:4, impactLabels);

cohort.Justice_Impact_Label = categorical( ...
    cohort.Justice_Impact4, 1:4, impactLabels);

%% Produce the missing-data summary

variablesToCheck = [
    outcomeVariables
    predictorVariables
];

totalN = height(cohort);
missingCount = zeros(numel(variablesToCheck), 1);
validCount = zeros(numel(variablesToCheck), 1);
missingPercent = zeros(numel(variablesToCheck), 1);

for i = 1:numel(variablesToCheck)
    variableName = variablesToCheck(i);
    values = cohort.(variableName);

    missingCount(i) = sum(ismissing(values));
    validCount(i) = totalN - missingCount(i);
    missingPercent(i) = 100 * missingCount(i) / totalN;
end

qualityControl = table( ...
    variablesToCheck, ...
    validCount, ...
    missingCount, ...
    missingPercent, ...
    'VariableNames', { ...
        'Variable', ...
        'Valid_N', ...
        'Missing_N', ...
        'Missing_Percent'});

disp(" ");
disp("Missing-data summary:");
disp(qualityControl);

%% Calculate the strict complete-case sample

completeCaseVariables = [
    outcomeVariables
    predictorVariables
];

completeCaseIndicator = true(height(cohort), 1);

for i = 1:numel(completeCaseVariables)
    variableName = completeCaseVariables(i);
    completeCaseIndicator = completeCaseIndicator & ...
        ~ismissing(cohort.(variableName));
end

strictCompleteCaseN = sum(completeCaseIndicator);

fprintf("\nStrict complete-case sample: N = %d\n", ...
    strictCompleteCaseN);

assert(strictCompleteCaseN == 2358, ...
    "Expected 2,358 strict complete cases, but found %d.", ...
    strictCompleteCaseN);

%% Save outputs

cleanMatFile = fullfile(outputFolder, ...
    "ATP_W152_Form1_Cleaned_Cohort.mat");

cleanCsvFile = fullfile(outputFolder, ...
    "ATP_W152_Form1_Cleaned_Cohort.csv");

qcFile = fullfile(outputFolder, ...
    "ATP_W152_Form1_Quality_Control.csv");

save(cleanMatFile, ...
    "cohort", ...
    "qualityControl", ...
    "requiredVariables", ...
    "outcomeVariables", ...
    "predictorVariables", ...
    "weightVariable", ...
    "completeCaseIndicator", ...
    "strictCompleteCaseN");

writetable(cohort, cleanCsvFile);
writetable(qualityControl, qcFile);

fprintf("\nCleaned MATLAB cohort saved to:\n%s\n", cleanMatFile);
fprintf("\nCleaned cohort CSV saved to:\n%s\n", cleanCsvFile);
fprintf("\nQuality-control table saved to:\n%s\n", qcFile);
fprintf("\nStep 1 completed successfully.\n");

%% Local function

function recodedOutcome = recodeInstitutionalImpact(originalOutcome)

    recodedOutcome = NaN(size(originalOutcome));

    % Positive
    recodedOutcome( ...
        originalOutcome == 1 | originalOutcome == 2) = 1;

    % Equally positive and negative
    recodedOutcome(originalOutcome == 3) = 2;

    % Negative
    recodedOutcome( ...
        originalOutcome == 4 | originalOutcome == 5) = 3;

    % Not sure
    recodedOutcome(originalOutcome == 6) = 4;
end