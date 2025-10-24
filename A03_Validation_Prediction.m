%% K-S data processing
% This script loads experimental data, normalizes it, and creates both
% scatter and contour plots for the original and processed data. It also
% performs a similarity analysis on the normalized datasets.

clc, clear, close all

tic

% Load data: The .mat file should contain EXP01_D, EXP01_T, EXP02_D, EXP02_T
% Expected format:
% [NaN x1   x2   x3 ...
%   y1 z11  z12  z13 ...
%   y2 z21  z22  z23 ...
%   ...]
load A02_K_S_dat.mat;

% Check if the expected variables exist
if ~exist('EXP01_D', 'var') || ~exist('EXP01_T', 'var') || ...
   ~exist('EXP02_D', 'var') || ~exist('EXP02_T', 'var')
    error('The loaded .mat file does not contain the expected variables (EXP01_D, EXP01_T, EXP02_D, EXP02_T).');
end


%% Section 1: Data Processing and Visualization
% This section plots the original data and the normalized data by calling a
% reusable plotting function (plot_data_subplot.m is assumed to be in the path).

% --- Consolidate datasets and titles for looping ---
datasets = {EXP01_D, EXP01_T, EXP02_D, EXP02_T};
plotTitles = {'Experiment 01 - Dataset D: Z vs Y', ...
              'Experiment 01 - Dataset T: Z vs Y', ...
              'Experiment 02 - Dataset D: Z vs Y', ...
              'Experiment 02 - Dataset T: Z vs Y'};

% --- Plotting Original Data ---
figure('Name', 'All Datasets Comparison');
for k = 1:length(datasets)
    subplot(2, 2, k);
    plot_data_subplot(datasets{k}, plotTitles{k}, 'Z-value');
end

% --- Data Normalization ---
normalized_datasets = cell(size(datasets));
for k = 1:length(datasets)
    dataMatrix = datasets{k};
    Z_original = dataMatrix(2:end, 2:end);
    Z_normalized = zeros(size(Z_original));
    num_cols = size(Z_original, 2);

    for j = 1:num_cols
        col = Z_original(:, j);
        min_val = min(col);
        max_val = max(col);
        range = max_val - min_val;
        if range == 0
            Z_normalized(:, j) = 0; % Avoid division by zero
        else
            Z_normalized(:, j) = (col - min_val) / range;
        end
    end
    
    normalized_matrix = dataMatrix;
    normalized_matrix(2:end, 2:end) = Z_normalized;
    normalized_datasets{k} = normalized_matrix;
end

% Create normalized variables in the workspace
EXP01_D_nor = normalized_datasets{1};
EXP01_T_nor = normalized_datasets{2};
EXP02_D_nor = normalized_datasets{3};
EXP02_T_nor = normalized_datasets{4};

% --- Plotting Normalized Data ---
normalized_plotTitles = cellfun(@(s) [s, ' (Normalized)'], plotTitles, 'UniformOutput', false);
figure('Name', 'Normalized Datasets Comparison');
for k = 1:length(normalized_datasets)
    subplot(2, 2, k);
    plot_data_subplot(normalized_datasets{k}, normalized_plotTitles{k}, 'Normalized Z-value (0-1)');
end


%% Section 2: Contour Plots
% This section creates filled contour plots for both the original and the
% normalized datasets using the reusable plot_contour_subplot function.

% --- Consolidate data for concise plotting ---
all_contour_data = {datasets, normalized_datasets};
contour_figure_names = {'Contour Plots of Original Data', 'Contour Plots of Normalized Data'};
base_contour_titles = {'Contour Plot of Experiment 01 - Dataset D', ...
                       'Contour Plot of Experiment 01 - Dataset T', ...
                       'Contour Plot of Experiment 02 - Dataset D', ...
                       'Contour Plot of Experiment 02 - Dataset T'};

% --- Loop through original and normalized data types ---
for i = 1:length(all_contour_data)
    figure('Name', contour_figure_names{i});
    current_datasets = all_contour_data{i};
    
    % Adjust titles for normalized data
    if i == 2
        current_titles = cellfun(@(s) [s, ' (Normalized)'], base_contour_titles, 'UniformOutput', false);
    else
        current_titles = base_contour_titles;
    end
    
    % Loop through the four individual datasets and plot
    for k = 1:length(current_datasets)
        subplot(2, 2, k);
        plot_contour_subplot(current_datasets{k}, current_titles{k});
    end
end


%% Section 2.5: Average Contour Plot of All Normalized Data
% This section computes the average of all four normalized datasets and
% creates a single contour plot of the result.

figure('Name', 'Average Contour Plot of All Normalized Data');

% --- Extract Z-values from all normalized datasets ---
Z1 = normalized_datasets{1}(2:end, 2:end);
Z2 = normalized_datasets{2}(2:end, 2:end);
Z3 = normalized_datasets{3}(2:end, 2:end);
Z4 = normalized_datasets{4}(2:end, 2:end);

% --- Calculate the average of all four Z matrices ---
Z_avg_all = (Z1 + Z2 + Z3 + Z4) / 4;

% --- Create a new data matrix for the averaged data ---
% Use the first normalized dataset as a template for coordinates
avg_all_data_matrix = normalized_datasets{1}; 
avg_all_data_matrix(2:end, 2:end) = Z_avg_all;

% --- Create title and plot the average data ---
title_str = 'Contour Plot of the Average of All Normalized Datasets';
plot_contour_subplot(avg_all_data_matrix, title_str);


%% Section 3: Similarity Analysis of Normalized Datasets
% This section evaluates the similarity between the four normalized datasets
% and their average by calculating pairwise Pearson correlation coefficients
% and visualizing the results as a heatmap.

figure('Name', 'Correlation Matrix of Normalized Datasets and Average');

% --- Prepare data for correlation ---
% Combine the four normalized datasets with their average
datasets_for_corr = [normalized_datasets, {avg_all_data_matrix}];
num_datasets = length(datasets_for_corr);
dataset_names = {'D01', 'T01', 'D02', 'T02', 'Average'};
correlation_matrix = eye(num_datasets); % Initialize with 1s on the diagonal

% --- Calculate pairwise correlation coefficients ---
for i = 1:num_datasets
    for j = i + 1:num_datasets
        % Extract the Z-value matrices
        Z1_matrix = datasets_for_corr{i}(2:end, 2:end);
        Z2_matrix = datasets_for_corr{j}(2:end, 2:end);
        
        % Unroll the matrices into vectors to calculate correlation
        Z1_vector = Z1_matrix(:);
        Z2_vector = Z2_matrix(:);
        
        % Calculate the correlation coefficient
        C = corrcoef(Z1_vector, Z2_vector);
        correlation_value = C(1, 2);
        
        % Store the value in the symmetric correlation matrix
        correlation_matrix(i, j) = correlation_value;
        correlation_matrix(j, i) = correlation_value;
    end
end

% --- Visualize the correlation matrix as a heatmap ---
h = heatmap(dataset_names, dataset_names, correlation_matrix);
h.Title = 'Pairwise Correlation of Normalized Z-Values (including Average)';
h.Colormap = jet;
h.ColorLimits = [min(correlation_matrix(:), [], 'omitnan') 1]; % Adjust color limits for better contrast

fprintf('\n--- Correlation Matrix (including Average) ---\n');
disp(correlation_matrix);


%% Section 4: Column-wise Correlation Analysis against Average
% This section correlates each column Z(y)|x_i from an individual
% normalized dataset against every column Z(y)|x_j from the averaged
% normalized dataset using a contour plot.

Z_avg = avg_all_data_matrix(2:end, 2:end);
dataset_names_short = {'D01', 'T01', 'D02', 'T02'}; % For plot titles
x_values = datasets{1}(1, 2:end); % Extract x-values for labels
all_corr_maps = cell(1, length(normalized_datasets)); % Store maps for reuse

% --- Calculate all correlation maps first ---
for k = 1:length(normalized_datasets)
    Z_individual = normalized_datasets{k}(2:end, 2:end);
    [~, num_x] = size(Z_individual);
    corr_map = zeros(num_x, num_x);
    
    for i = 1:num_x % Column index from individual dataset
        for j = 1:num_x % Column index from average dataset
            col_individual = Z_individual(:, i);
            col_avg = Z_avg(:, j);
            C = corrcoef(col_individual, col_avg);
            corr_map(i, j) = C(1, 2);
        end
    end
    all_corr_maps{k} = corr_map; % Store the calculated map
end

% --- Create linear scale figure ---
figure('Name', 'Column-wise Correlation Contour Maps vs Average');
for k = 1:length(normalized_datasets)
    subplot(2, 2, k);
    plot_correlation_contour(x_values, all_corr_maps{k}, dataset_names_short{k}, false);
end

% --- Create log scale figure ---
figure('Name', 'Column-wise Correlation Contour Maps vs Average (Log Scale)');
for k = 1:length(normalized_datasets)
    subplot(2, 2, k);
    plot_correlation_contour(x_values, all_corr_maps{k}, dataset_names_short{k}, true);
end


%% Section 5: In-Sample Predictive Performance
% This section tests the predictive power of the correlation method. For
% each column in an individual dataset, it finds the column in the average
% dataset that has the highest correlation. The x-value of that best-match
% column is the prediction (x_hat). The results are saved to a table.

figure('Name', 'Predictive Performance: True x vs Predicted x (Linear & Log)');
prediction_tables = struct(); % Initialize a structure to hold the prediction tables

% Loop through each of the four normalized datasets
for k = 1:length(normalized_datasets)
    
    Z_individual = normalized_datasets{k}(2:end, 2:end);
    [~, num_x] = size(Z_individual);
    
    x_true_set = zeros(1, num_x);
    x_pred_set = zeros(1, num_x);
    
    % For each column i in the individual dataset...
    for i = 1:num_x
        z_obs = Z_individual(:, i);
        x_true = x_values(i);
        
        % Calculate its correlation with every column j in the average dataset
        correlations = zeros(1, num_x);
        for j = 1:num_x
            z_ref = Z_avg(:, j);
            C = corrcoef(z_obs, z_ref);
            correlations(j) = C(1, 2);
        end
        
        % Find the x-value (x_j) from the average set that gives the highest correlation
        [~, max_idx] = max(correlations);
        x_hat = x_values(max_idx);
        
        % Store the true and predicted pair
        x_true_set(i) = x_true;
        x_pred_set(i) = x_hat;
    end
    
    % --- Save results to a table within the structure ---
    T = table(x_true_set', x_pred_set', 'VariableNames', {'True_X', 'Predicted_X'});
    fieldName = ['T_', dataset_names_short{k}];
    prediction_tables.(fieldName) = T;
    
    % --- Plot results on a linear scale (top row) ---
    subplot(2, 4, k);
    title(['Prediction for ', dataset_names_short{k}]);
    plot_prediction_scatter(x_true_set, x_pred_set, x_values, false);
    if k == 1
        legend('Prediction', 'Perfect Fit', 'Location', 'northwest');
    end
    
    % --- Plot results on a log-log scale (bottom row) ---
    subplot(2, 4, k + 4);
    plot_prediction_scatter(x_true_set, x_pred_set, x_values, true);
end

fprintf('\n--- Predictive performance data saved to the "prediction_tables" structure. ---\n');
disp('Each field (e.g., T_D01) contains a table of true vs. predicted x-values.');


%% Section 6: Out-of-Sample Predictive Performance (Cross-Validation)
% This section performs two types of cross-validation to test the model's
% ability to generalize to new, unseen data.

%% Section 6A: Leave-One-Out Cross-Validation (Column-wise)
% In this method, each individual column (Z(y)|x=x_i) from each dataset is
% held out one at a time. The reference "fingerprint" is built by averaging
% all other columns. This is computationally intensive but provides a robust
% estimate of model performance.

fprintf('\n--- Starting Section 6A: Leave-One-Out Cross-Validation... ---\n');
figure('Name', 'LOOCV Predictive Performance (Column-wise)');
LOOCV_tables = struct();
all_Z_matrices = {Z1, Z2, Z3, Z4};
Z_total_sum = Z1 + Z2 + Z3 + Z4;

for k = 1:length(normalized_datasets) % Loop through each dataset
    
    Z_individual = all_Z_matrices{k};
    [~, num_x] = size(Z_individual);
    x_true_set = zeros(1, num_x);
    x_pred_set = zeros(1, num_x);
    
    % For each column 'i' to be left out...
    for i = 1:num_x
        z_obs = Z_individual(:, i);
        x_true = x_values(i);
        
        % --- Construct the specialized LOOCV reference fingerprint ---
        Z_ref_loocv = zeros(size(Z_avg));
        for j = 1:num_x % Build each column 'j' of the reference
            if i == j % If this is the column being tested
                % The reference average is built from the other 3 datasets
                Z_sum_for_ref_col = Z_total_sum(:, j) - Z_individual(:, j);
                Z_ref_loocv(:, j) = Z_sum_for_ref_col / 3;
            else
                % For all other columns, the reference is the standard average
                Z_ref_loocv(:, j) = Z_avg(:, j);
            end
        end
        
        % --- Perform correlation and prediction ---
        correlations = zeros(1, num_x);
        for j = 1:num_x
            z_ref = Z_ref_loocv(:, j);
            C = corrcoef(z_obs, z_ref);
            correlations(j) = C(1, 2);
        end
        [~, max_idx] = max(correlations);
        x_hat = x_values(max_idx);
        
        % Store result
        x_true_set(i) = x_true;
        x_pred_set(i) = x_hat;
    end
    
    % --- Save results and plot ---
    T = table(x_true_set', x_pred_set', 'VariableNames', {'True_X', 'Predicted_X'});
    fieldName = ['T_', dataset_names_short{k}];
    LOOCV_tables.(fieldName) = T;
    
    % Linear plot
    subplot(2, 4, k);
    title(['LOOCV for ', dataset_names_short{k}]);
    plot_prediction_scatter(x_true_set, x_pred_set, x_values, false);
    
    % Log plot
    subplot(2, 4, k + 4);
    plot_prediction_scatter(x_true_set, x_pred_set, x_values, true);
end
fprintf('--- LOOCV complete. Results stored in "LOOCV_tables". ---\n');

%% Section 6B: 4-Fold Cross-Validation (Dataset-wise)
% In this method, one entire dataset is held out as the test set, while the
% remaining three are used to build the reference fingerprint. This process
% is repeated four times, with each dataset serving as the test set once.

fprintf('\n--- Starting Section 6B: 4-Fold Cross-Validation... ---\n');
figure('Name', '4-Fold CV Predictive Performance (Dataset-wise)');
FourFoldCV_tables = struct();

for k = 1:4 % Loop for which dataset to leave out
    
    % --- Define training and testing sets ---
    test_idx = k;
    train_idx = setdiff(1:4, test_idx);
    
    % --- Build reference fingerprint from the 3 training datasets ---
    Z_train_sum = all_Z_matrices{train_idx(1)} + ...
                  all_Z_matrices{train_idx(2)} + ...
                  all_Z_matrices{train_idx(3)};
    Z_ref_4fold = Z_train_sum / 3;
    
    % --- Get the test data (the one dataset left out) ---
    Z_test = all_Z_matrices{test_idx};
    [~, num_x] = size(Z_test);
    x_true_set = zeros(1, num_x);
    x_pred_set = zeros(1, num_x);
    
    % --- Make predictions for every column in the test set ---
    for i = 1:num_x
        z_obs = Z_test(:, i);
        x_true = x_values(i);
        
        correlations = zeros(1, num_x);
        for j = 1:num_x
            z_ref = Z_ref_4fold(:, j);
            C = corrcoef(z_obs, z_ref);
            correlations(j) = C(1, 2);
        end
        [~, max_idx] = max(correlations);
        x_hat = x_values(max_idx);
        
        x_true_set(i) = x_true;
        x_pred_set(i) = x_hat;
    end
    
    % --- Save results and plot ---
    T = table(x_true_set', x_pred_set', 'VariableNames', {'True_X', 'Predicted_X'});
    fieldName = ['T_Test_on_', dataset_names_short{test_idx}];
    FourFoldCV_tables.(fieldName) = T;
    
    % Linear plot
    subplot(2, 4, k);
    title(['4-Fold CV (Test on ', dataset_names_short{k}, ')']);
    plot_prediction_scatter(x_true_set, x_pred_set, x_values, false);
    
    % Log plot
    subplot(2, 4, k + 4);
    plot_prediction_scatter(x_true_set, x_pred_set, x_values, true);
end
fprintf('--- 4-Fold CV complete. Results stored in "FourFoldCV_tables". ---\n');

%% Section 7: Export Results to Excel
% This section saves the prediction and cross-validation results into
% separate timestamped Excel files.

fprintf('\n--- Starting Section 7: Exporting results to Excel... ---\n');

% --- Define data to export ---
tables_to_export = {prediction_tables, LOOCV_tables, FourFoldCV_tables};
base_filenames   = {'prediction_tables', 'LOOCV_tables', 'FourFoldCV_tables'};

% --- Generate timestamp for file naming ---
timestamp = datestr(now, 'mm_dd_HH_MM_SS');

% --- Loop through each structure and save it to an Excel file ---
for i = 1:length(tables_to_export)
    
    current_structure = tables_to_export{i};
    base_name = base_filenames{i};
    
    % Construct the full filename
    filename = sprintf('A03_%s_%s.xlsx', base_name, timestamp);
    
    % Get the names of the tables within the structure (e.g., 'T_D01')
    sheet_names = fieldnames(current_structure);
    
    fprintf('Writing to file: %s\n', filename);
    
    % Loop through each table and write it to a new sheet
    for j = 1:length(sheet_names)
        sheet_name = sheet_names{j};
        table_to_write = current_structure.(sheet_name);
        
        % Write the table to the specified sheet in the Excel file
        writetable(table_to_write, filename, 'Sheet', sheet_name);
        fprintf('  - Sheet ''%s'' written.\n', sheet_name);
    end
end

fprintf('--- Excel export complete. ---\n');

%% Section 8: Prediction on New, Unseen Data
% This section loads a new dataset, validates its dimensions, and uses the
% pre-calibrated average model (fingerprint) to predict the x-value for
% each of its data columns.

fprintf('\n--- Starting Section 8: Prediction on New Data... ---\n');

try
    % --- Load the new data file ---
    % This file should contain a single variable, e.g., 'Z_new'
    % load A02_K_S_dat_new.mat; % IMPORTANT: Assumes this file exists
    
    % --- Data Validation ---
    if ~exist('Z_new', 'var')
        error('The file A02_K_S_dat_new.mat must contain a variable named ''Z_new''.');
    end
    
    y_original = datasets{1}(2:end, 1);
    y_new = Z_new(2:end, 1);
    
    if ~isequal(y_original, y_new)
        error('Y-coordinates of new data do not match the original calibration data. Prediction aborted.');
    end
    
    fprintf('New data loaded and y-coordinates validated successfully.\n');
    
    % --- Perform Prediction ---
    Z_to_predict = Z_new(2:end, 2:end);
    [~, num_new_cols] = size(Z_to_predict);
    predicted_x_new = zeros(1, num_new_cols);
    
    % For each column in the new dataset...
    for k = 1:num_new_cols
        z_obs_unnormalized = Z_to_predict(:, k);
        
        % Normalize the new column using its own min/max
        min_val = min(z_obs_unnormalized);
        max_val = max(z_obs_unnormalized);
        range = max_val - min_val;
        if range == 0
            z_obs_normalized = zeros(size(z_obs_unnormalized));
        else
            z_obs_normalized = (z_obs_unnormalized - min_val) / range;
        end
        
        % Correlate against the reference fingerprint (Z_avg)
        [~, num_x_ref] = size(Z_avg);
        correlations = zeros(1, num_x_ref);
        for j = 1:num_x_ref
            z_ref = Z_avg(:, j);
            C = corrcoef(z_obs_normalized, z_ref);
            correlations(j) = C(1, 2);
        end
        
        % Find the best match and store the predicted x-value
        [~, max_idx] = max(correlations);
        predicted_x_new(k) = x_values(max_idx);
    end
    
    % --- Summarize and Export Results ---
    T_new_predictions = table((1:num_new_cols)', predicted_x_new', ...
        'VariableNames', {'New_Data_Column_Index', 'Predicted_X_Value'});
        
    fprintf('\n--- New Data Prediction Results ---\n');
    disp(T_new_predictions);
    
    % Export to a new timestamped Excel file
    new_pred_filename = sprintf('A03_New_Predictions_%s.xlsx', timestamp);
    writetable(T_new_predictions, new_pred_filename, 'Sheet', 'Predictions');
    
    fprintf('New predictions successfully exported to: %s\n', new_pred_filename);
    
catch ME
    % Catch errors (e.g., file not found) and display a helpful message
    if strcmp(ME.identifier, 'MATLAB:load:couldNotReadFile')
        fprintf('\nERROR in Section 8: Could not find the new data file "A02_K_S_dat_new.mat".\n');
        fprintf('Please ensure the file is in the MATLAB path and contains a variable named "Z_new".\n');
    else
        % Display any other errors that might occur
        rethrow(ME);
    end
end


% Clean up temporary variables
clearvars -except EXP* prediction_tables LOOCV_tables FourFoldCV_tables T_new_predictions
toc

