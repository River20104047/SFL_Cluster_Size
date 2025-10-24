%% Area, Overlap, and Geospatial Simulation Analysis 
%
% Description:
% This script performs a three-part analysis on sampling track data.
%   Part A. Calculates the area of individual sampling swaths and quantifies
%       the degree of overlap between them.
%   Part B. Generates a spatially correlated random field on an OPTIMIZED
%       grid around the swaths, assigns its values to the sampled areas,
%       and computes statistics for each swath.
%   Part C. Compares the simulated data against observed data by assessing
%       the similarity of their distributions using the two-sample
%       Kolmogorov-Smirnov (K-S) test.
%
% Version History:
%   v08.0 (2025/09/11): Reverted grid generation in Sec 4 to original stable
%       algorithm. Applied K-S test modifications to Part C.
%   v07.0 (2025/09/11): Replaced RMSE comparison with a distribution-based
%       Kolmogorov-Smirnov (K-S) test.
%   v06.1 (2025/09/04): Added a waitbar with Estimated Time Remaining (ETR)
%       for the main simulation loop.
%
% Author:
%   Zijiang Yang (Revised by Gemini)
%% --- 0. Workspace Preparation ---
%clc;            % Clear Command Window
%clear;          % Clear workspace variables
close all;       % Close all figures
tic;             % Start timer

%% --- 1. Input Parameters ---
% This section contains configurable parameters.

% --- A. Data Input Parameters ---
filename     = 'A01_EXP01-conbined.xlsx'; % Source Excel file for survey tracks
filename_obs = 'A01_EXP01-observed data (pooled).xlsx';  % Source Excel file for observed measurements

% --- B. Sampling Swath Parameters ---
% Define the sheets and corresponding dredge widths for each sampling track.
% The order of L must match the order of sheets.
% --- Dataset for EXP01 ---
sheets = {'R3-S1', 'R2-S1', 'R1-S1','R3-S2', 'R1-S2', 'R2-S2', 'R3-S3', 'R1-S3', 'R2-S3','R3-S4', 'R3-S5', 'R1-S4', 'R2-S4', 'R3-S6', 'R1-S5', 'R3-S7', 'R2-S5', 'R3-S8','R1-S6', 'R2-S6', 'R3-S9'};
L = [2.75, 9, 9, 2.75, 9, 9, 2.75, 9, 9, 2.75, 2.75, 9, 9, 2.75, 9, 2.75, 9, 2.75, 9, 9, 2.75]; % Dredge width (m) for each sheet

% --- Dataset for EXP02 ---
% sheets = {'R2-S1', 'R1-S1', 'R3-S1', 'R3-S2', 'R2-S2', 'R1-S2','R3-S3', 'R2-S3', 'R1-S3','R3-S4', 'R3-S5', 'R2-S4', 'R1-S4', 'R3-S6', 'R2-S5', 'R1-S5', 'R3-S7', 'R3-S8','R1-S6', 'R2-S6', 'R3-S9'};
% L = [9	9	2.75	2.75	9	9	2.75	9	9	2.75	2.75	9	9	2.75	9	9	2.75	2.75	9	9	2.75]; % meters

% --- C. Geospatial Simulation Parameters ---
range_values = [25:25:1000, 1100:100:5000]; % Spatial correlation range to test (m)
n_geosimu = 500;             % Number of simulations to run for each range value.
dx = 25;                   % Simulation grid spacing in x-direction (m).
dy = dx;                   % Simulation grid spacing in y-direction (m).
buffer_dist = dx;      % Further expand swath for domians of generating grid point 

% --- D. General Analysis and Visualization Parameters ---
m = 1; % Grid resolution for calculations (m).

% --- E. Figure Generation Control ---
% Use this struct to turn figures on (true) or off (false).
plotControls.showCumulativeCoverage = true;  % Figure from Part A: Shows the map of swath overlaps.
plotControls.showSimulatedValues    = false; % Figure from Part B: Shows the assigned random field for the first run of each range.
plotControls.showKsVsRange          = false;  % Figure from Part C: Shows the final K-S vs. Kriging Range plot.

% --- Sanity Check ---
if length(L) ~= length(sheets)
    error('Mismatch: The number of dredge widths (L) must equal the number of sheets.');
end

%% --- Part A: Swath Area and Overlap Analysis ---

%% --- 2. Data Loading and Coordinate Transformation ---
disp('--- Section 2: Loading data and transforming coordinates ---');

% Load Lat/Lon from Excel
all_raw_coords = cell(1, length(sheets));
for i = 1:length(sheets)
    data = readtable(filename, 'Sheet', sheets{i});
    all_raw_coords{i} = [data.SmoothedLatitude, data.SmoothedLongitude];
end

% Convert to Local XY Coordinates (meters)
utmProj = projcrs(32654);
allCoords = vertcat(all_raw_coords{:});

% Find the geographic extent of all tracks to define a local origin
min_all_lat = min(allCoords(:,1));
maxL = max(L);
[originX, originY] = projfwd(utmProj, min_all_lat, min(allCoords(:,2)));
originX = originX - ceil(maxL);
originY = originY - 5*ceil(maxL);

% Convert all tracks to the new local coordinate system
all_local_xy = cell(1, length(sheets));
for i = 1:length(sheets)
    [utmX, utmY] = projfwd(utmProj, all_raw_coords{i}(:,1), all_raw_coords{i}(:,2));
    all_local_xy{i} = [utmX - originX, utmY - originY];
end

% Create High-Resolution Calculation Grid
all_xy_matrix = vertcat(all_local_xy{:});
xRange = 0:m:ceil(max(all_xy_matrix(:,1))) + ceil(maxL);
yRange = 0:m:ceil(max(all_xy_matrix(:,2))) + ceil(maxL);
[X, Y] = meshgrid(xRange, yRange);
gridPoints = [X(:), Y(:)];

disp('Data loading and coordinate transformation complete.');

%% --- 3. Swath Area and Overlap Analysis ---
disp('--- Section 3: Calculating swath area and overlap statistics ---');

% Generate Swath Masks and Calculate Statistics
num_rows = length(yRange);
num_cols = length(xRange);
num_swaths = length(sheets);

all_swath_masks = cell(1, num_swaths);
cumulative_mask = zeros(size(gridPoints, 1), 1);
swathSummary = zeros(num_swaths, num_swaths);
all_swath_polys = polyshape(); 

for i = 1:num_swaths
    fprintf('Processing swath %d/%d (L=%.2f)...\n', i, num_swaths, L(i));
    
    R = L(i) / 2;
    swathPoly = polybuffer(all_local_xy{i}, 'lines', R);
    
    if i == 1
        all_swath_polys = swathPoly;
    else
        all_swath_polys = union(all_swath_polys, swathPoly);
    end

    poly_verts_col = (swathPoly.Vertices(:,1) - xRange(1)) / m + 1;
    poly_verts_row = (swathPoly.Vertices(:,2) - yRange(1)) / m + 1;
    mask = poly2mask(poly_verts_col, poly_verts_row, num_rows, num_cols);
    all_swath_masks{i} = mask(:);

    new_cumulative_mask = cumulative_mask + double(all_swath_masks{i});
    for z = 1:num_swaths
        count = sum(all_swath_masks{i} & (new_cumulative_mask == z));
        swathSummary(i, z) = count;
    end
    cumulative_mask = new_cumulative_mask;
end

% Format and Display Statistics Tables
swathNames = arrayfun(@(i) sprintf('Swath%02d', i), 1:num_swaths, 'UniformOutput', false);
zLabels = arrayfun(@(z) sprintf('n_overlap_%02d', z), 1:num_swaths, 'UniformOutput', false);
areaPerPoint = m^2;
swathArea = swathSummary * areaPerPoint;
areaTable = array2table([swathArea, sum(swathArea, 2)], 'VariableNames', [zLabels, {'Area_total_m2'}], 'RowNames', swathNames);

% Visualize Cumulative Coverage
if plotControls.showCumulativeCoverage
    Z_matrix = reshape(cumulative_mask, num_rows, num_cols);
    figure('Name', 'Cumulative Coverage Image');
    h_img = imagesc(xRange, yRange, Z_matrix);
    set(gca, 'YDir', 'normal', 'color', 'w');
    set(h_img, 'AlphaData', Z_matrix > 0);
    axis equal; axis tight;
    xlabel('X (m)'); ylabel('Y (m)');
    title('Cumulative Coverage (Overlap Count)');
    colormap('sky'); colorbar;
    zmax = max(Z_matrix(:), [], 'omitnan');
    if isfinite(zmax) && zmax > 0; caxis([1, zmax]); end
end

%% --- Part B: Geospatial Simulation and Analysis ---

%% --- 4. Geospatial Simulation and Value Assignment ---
disp('--- Section 4: Performing batch geospatial simulations ---');

% --- Create an optimized grid around swaths (Original Algorithm) ---
fprintf('Defining simulation domain with a %.0f m buffer around all swaths.\n', buffer_dist);
simulationDomainPoly = polybuffer(all_swath_polys, buffer_dist);

% Create a candidate grid covering the whole area
x_extent = xRange(end) - xRange(1);
y_extent = yRange(end) - yRange(1);
nx = round(x_extent / dx) + 1;
ny = round(y_extent / dy) + 1;
xKrig = linspace(xRange(1), xRange(end), nx);
yKrig = linspace(yRange(1), yRange(end), ny);
[XK, YK] = meshgrid(xKrig, yKrig);
candidateGrid = [XK(:), YK(:)];

% Filter the grid to keep only points inside our simulation domain
is_inside = inpolygon(candidateGrid(:,1), candidateGrid(:,2), simulationDomainPoly.Vertices(:,1), simulationDomainPoly.Vertices(:,2));
KrigingGrid = candidateGrid(is_inside, :);

fprintf('Optimized simulation grid: Reduced from %d to %d points.\n', size(candidateGrid,1), size(KrigingGrid,1));
% --- End of Grid Generation ---

D = pdist2(KrigingGrid, KrigingGrid);

% Start Batch Simulation
total_runs = length(range_values) * n_geosimu;
run_counter = 0;
h_waitbar = waitbar(0, 'Initializing simulations...', 'Name', 'Geospatial Simulation Progress');
loop_timer = tic;

all_results = struct('Range', cell(1, total_runs), 'SimulationRun', cell(1, total_runs), 'ResultsTable', cell(1, total_runs));

for current_range = range_values
    fprintf('\n--- Processing for Range = %d ---\n', current_range);
    
    simParams.range = current_range;
    simParams.sill = 1;
    simParams.nugget = 0.0;
    
    Cov_matrix = zeros(size(D));
    h_in_range = D <= simParams.range;
    h_vals = D(h_in_range);
    Cov_matrix(h_in_range) = simParams.sill * (1 - 1.5 * (h_vals / simParams.range) + 0.5 * (h_vals / simParams.range).^3);
    Cov_matrix(1:size(KrigingGrid,1)+1:end) = simParams.sill;
    
    try
        L_chol = chol(Cov_matrix, 'lower');
    catch ME
        warning('Covariance matrix not strictly positive definite for range %d. Adding epsilon.', current_range);
        epsilon = 1e-8 * simParams.sill;
        Cov_matrix(1:size(KrigingGrid,1)+1:end) = Cov_matrix(1:size(KrigingGrid,1)+1:end) + epsilon;
        L_chol = chol(Cov_matrix, 'lower');
    end
    
    for sim_run = 1:n_geosimu
        run_counter = run_counter + 1;
        
        elapsed_time = toc(loop_timer);
        avg_time_per_run = elapsed_time / run_counter;
        runs_remaining = total_runs - run_counter;
        etr_seconds = runs_remaining * avg_time_per_run;
        
        if etr_seconds > 3600
            etr_str = datestr(etr_seconds/86400, 'HH:MM:SS');
        else
            etr_str = datestr(etr_seconds/86400, 'MM:SS');
        end
        
        waitbar_msg = sprintf('Simulation %d / %d (Range: %d)\nEstimated Time Remaining: %s', ...
                              run_counter, total_runs, current_range, etr_str);
        
        waitbar(run_counter / total_runs, h_waitbar, waitbar_msg);
        
        fprintf('  [%s] Running simulation %d/%d for range %d...\n', datestr(now, 'HH:MM:SS'), sim_run, n_geosimu, current_range);
        
        w = randn(size(KrigingGrid, 1), 1);
        simulated_values = L_chol * w;
        
        in_swath_mask = (cumulative_mask > 0);
        active_gridPoints = gridPoints(in_swath_mask, :);
        idx_of_closest = dsearchn(KrigingGrid, active_gridPoints);
        assigned_values_for_active_points = simulated_values(idx_of_closest);
        final_assigned_values = NaN(size(gridPoints, 1), 1);
        final_assigned_values(in_swath_mask) = assigned_values_for_active_points;
        
        sum_of_values_per_swath = zeros(num_swaths, 1);
        normalized_value_per_swath = zeros(num_swaths, 1);
        for i = 1:num_swaths
            swath_mask = all_swath_masks{i};
            values_in_swath = final_assigned_values(swath_mask);
            sum_of_values_per_swath(i) = sum(values_in_swath, 'omitnan');
            swath_area = areaTable{i, 'Area_total_m2'};
            if swath_area > 0
                normalized_value_per_swath(i) = sum_of_values_per_swath(i) / swath_area;
            else
                normalized_value_per_swath(i) = 0;
            end
        end
        summaryTable = table(sum_of_values_per_swath, normalized_value_per_swath, 'RowNames', areaTable.Properties.RowNames);
        
        all_results(run_counter).Range = current_range;
        all_results(run_counter).SimulationRun = sim_run;
        all_results(run_counter).ResultsTable = summaryTable;
        
        if sim_run == 1 && plotControls.showSimulatedValues
            Final_Assigned_Grid = reshape(final_assigned_values, num_rows, num_cols);
            figure('Name', sprintf('Assigned Values (Range=%d, Run 1)', current_range));
            hold on;
            set(gca, 'color', 'w');
            h = imagesc(xRange, yRange, Final_Assigned_Grid);
            set(h, 'AlphaData', ~isnan(Final_Assigned_Grid));
            hold off; axis equal; axis tight;
            title(sprintf('Assigned Values (Range=%d, Run 1)', current_range));
            colorbar; colormap(jet);
        end
    end
end

if exist('h_waitbar', 'var') && ishandle(h_waitbar)
    close(h_waitbar);
end
disp('All simulations complete.');

%% --- 5. Export Simulation Data to Excel ---
disp('--- Section 5: Summarizing simulation results and exporting to Excel ---');

all_summaries_table = table();
for current_range = range_values
    range_indices = find([all_results.Range] == current_range);
    normalized_values_matrix = zeros(num_swaths, n_geosimu);
    for k = 1:length(range_indices)
        idx = range_indices(k);
        normalized_values_matrix(:, k) = all_results(idx).ResultsTable.normalized_value_per_swath;
    end
    
    mean_normalized_value = mean(normalized_values_matrix, 2);
    std_dev_normalized_value = std(normalized_values_matrix, 0, 2);
    
    mean_var_name = sprintf('Mean_Range_%d', current_range);
    std_var_name = sprintf('StdDev_Range_%d', current_range);
    temp_table = table(mean_normalized_value, std_dev_normalized_value, 'VariableNames', {mean_var_name, std_var_name});
    
    if isempty(all_summaries_table)
        all_summaries_table = temp_table;
        all_summaries_table.Properties.RowNames = areaTable.Properties.RowNames;
    else
        all_summaries_table = [all_summaries_table, temp_table];
    end
end

timestamp = datestr(now, 'mmdd_HHMMSS');
output_filename = sprintf('B01_GeoSimulation_%s.xlsx', timestamp);

writetable(areaTable, output_filename, 'Sheet', 'Swath Area Statistics', 'WriteRowNames', true);
fprintf('Exported swath area statistics.\n');

writetable(all_summaries_table, output_filename, 'Sheet', 'Statistical Summary All Ranges', 'WriteRowNames', true);
fprintf('Exported combined statistical summary.\n');

for current_range = range_values
    range_indices = find([all_results.Range] == current_range);
    normalized_values_matrix = zeros(num_swaths, n_geosimu);
    for k = 1:length(range_indices)
        idx = range_indices(k);
        normalized_values_matrix(:, k) = all_results(idx).ResultsTable.normalized_value_per_swath;
    end
    
    run_names = arrayfun(@(x) sprintf('Run_%03d', x), 1:n_geosimu, 'UniformOutput', false);
    range_details_table = array2table(normalized_values_matrix, 'VariableNames', run_names, 'RowNames', areaTable.Properties.RowNames);
    
    sheet_name = sprintf('%d', current_range);
    writetable(range_details_table, output_filename, 'Sheet', sheet_name, 'WriteRowNames', true);
    fprintf('Exported detailed results for range %d.\n', current_range);
end
fprintf('\nSuccessfully exported all data to: %s\n', output_filename);


%% --- Part C: Model Calibration and Validation (Using K-S Test) ---
% This section compares simulation results with observed data to find the
% best-fitting spatial correlation model by minimizing the dissimilarity
% between their respective data distributions.
disp('--- Part C: Calibrating model with Kolmogorov-Smirnov (K-S) test ---');

% --- Step 6: Load and Organize Data ---
disp('Organizing simulated and observed data...');
observed_data_table = readtable(filename_obs);

% Create NV struct (Normalized Values by Range)
NV = struct();
for current_range = range_values
    range_indices = find([all_results.Range] == current_range);
    normalized_values_matrix = zeros(num_swaths, n_geosimu);
    for k = 1:length(range_indices)
        idx = range_indices(k);
        normalized_values_matrix(:, k) = all_results(idx).ResultsTable.normalized_value_per_swath;
    end
    fieldName = sprintf('range_%d', current_range);
    NV.(fieldName) = normalized_values_matrix;
end

% Create NV_type struct (Normalized Values by Range and Gear Type)
unique_L = unique(L);
num_types = length(unique_L);
type_names = cell(1, num_types);
for i = 1:num_types; type_names{i} = sprintf('Type%d', i); end

fprintf('\n--- Gear Type Configuration ---\n');
for i = 1:num_types; fprintf('  %s corresponds to L = %.2f m\n', type_names{i}, unique_L(i)); end
fprintf('-----------------------------\n');

NV_type = struct();
for current_range = range_values
    range_fieldName = sprintf('range_%d', current_range);
    normalized_values_matrix = NV.(range_fieldName);
    NV_type.(range_fieldName) = struct();
    for i = 1:num_types
        current_L = unique_L(i);
        type_fieldName = type_names{i};
        type_indices = find(L == current_L);
        normalized_values_for_type = normalized_values_matrix(type_indices, :);
        NV_type.(range_fieldName).(type_fieldName) = normalized_values_for_type;
    end
end

% Organize Observed Data by Type
NV_type.obs = struct();
for i = 1:num_types
    current_L = unique_L(i);
    type_fieldName = type_names{i};
    obs_type_indices = find(observed_data_table.L == current_L);
    observed_values_for_type = observed_data_table.pc_m2(obs_type_indices);
    NV_type.obs.(type_fieldName) = observed_values_for_type;
end
disp('Data organization complete.');

% --- Steps 7 & 8 (Statistics and Rescaling) are no longer needed for K-S Test ---

% --- Step 9: Calculate and Summarize K-S Statistic ---
disp('Calculating K-S statistic for distribution similarity...');
KS_results = struct();
KS_summary = struct();
for current_range = range_values
    range_fieldName = sprintf('range_%d', current_range);
    KS_results.(range_fieldName) = struct();
    KS_summary.(range_fieldName) = struct();
    for i = 1:num_types
        type_fieldName = type_names{i};
        
        observed_values = NV_type.obs.(type_fieldName);
        simulated_values_matrix = NV_type.(range_fieldName).(type_fieldName);
        
        if isempty(simulated_values_matrix) || isempty(observed_values); continue; end
        
        num_simulations = size(simulated_values_matrix, 2);
        ks_statistic_vector = zeros(1, num_simulations);
        
        for j = 1:num_simulations
            simulated_values_for_run = simulated_values_matrix(:, j);
            [~, ~, kstat] = kstest2(observed_values, simulated_values_for_run);
            ks_statistic_vector(j) = kstat;
        end
        
        KS_results.(range_fieldName).(type_fieldName) = ks_statistic_vector;
        KS_summary.(range_fieldName).(type_fieldName).mean = mean(ks_statistic_vector);
        KS_summary.(range_fieldName).(type_fieldName).median = median(ks_statistic_vector);
        KS_summary.(range_fieldName).(type_fieldName).std = std(ks_statistic_vector);
    end
end
disp('K-S statistic calculation and summary complete.');

% --- Step 9.5: Calculate Mode and HDI for K-S Statistic Values ---
fprintf('\n--- Calculating Mode and HDI for K-S distributions ---\n');
for current_range = range_values
    range_fieldName = sprintf('range_%d', current_range);
    for i = 1:num_types
        type_fieldName = type_names{i};
        
        if ~isfield(KS_results.(range_fieldName), type_fieldName); continue; end
        ks_vector = KS_results.(range_fieldName).(type_fieldName);
        
        if isempty(ks_vector)
            fprintf('    No K-S data found for Range %d, Type %s. Skipping.\n', current_range, type_fieldName);
            continue;
        end
        
        % --- ROBUSTNESS FIX START ---
        % Check for low variance before attempting interpolation
        if std(ks_vector) < 1e-9 
            % If variance is negligible, all values are essentially a single value.
            % Set mode and HDI bounds to that single value as a robust fallback.
            single_value = ks_vector(1); % All values are the same, so just take the first one.
            mode_estimate = single_value;
            hdi_lower_bound = single_value;
            hdi_upper_bound = single_value;
            fprintf('    Low variance in K-S data for Range %d, Type %s. Using the single value as mode.\n', current_range, type_fieldName);
        else
            % Proceed with original calculation if there is enough variance
            bandwidth = 1.06 * std(ks_vector) * length(ks_vector)^(-1/5);
            [f, x] = ksdensity(ks_vector, 'Bandwidth', bandwidth, 'NumPoints', 1000);
            x_interp = linspace(min(x), max(x), 2000);
            f_interp = interp1(x, f, x_interp, 'pchip');
            f_interp = f_interp / (trapz(x_interp, f_interp));

            [~, idx_max] = max(f_interp);
            mode_estimate = x_interp(idx_max);

            sorted_f = sort(f_interp, 'descend');
            cumulative_f = cumsum(sorted_f * (x_interp(2) - x_interp(1)));
            hdi_density_level_idx = find(cumulative_f >= 0.95, 1, 'first');
            hdi_density_level = sorted_f(hdi_density_level_idx);
            hdi_indices = f_interp >= hdi_density_level;
            hdi_x_values = x_interp(hdi_indices);
            hdi_lower_bound = min(hdi_x_values);
            hdi_upper_bound = max(hdi_x_values);
            fprintf('    Calculated Mode and HDI for K-S: Range %d, Type %s\n', current_range, type_fieldName);
        end
        % --- ROBUSTNESS FIX END ---

        KS_summary.(range_fieldName).(type_fieldName).mode = mode_estimate;
        KS_summary.(range_fieldName).(type_fieldName).hdi_lower = hdi_lower_bound;
        KS_summary.(range_fieldName).(type_fieldName).hdi_upper = hdi_upper_bound;
        
    end
end
disp('Mode and HDI calculation for K-S distributions complete.');

% --- Step 10: Plot K-S Statistic vs. Range ---
if plotControls.showKsVsRange
    fprintf('\n--- Generating plot of K-S Statistic vs. Range ---\n');
    mean_ks_by_range = zeros(num_types, length(range_values));
    median_ks_by_range = zeros(num_types, length(range_values));
    std_ks_by_range = zeros(num_types, length(range_values));
    mode_ks_by_range = zeros(num_types, length(range_values));

    for i = 1:num_types
        type_fieldName = type_names{i};
        for j = 1:length(range_values)
            range_fieldName = sprintf('range_%d', range_values(j));
            
            if isfield(KS_summary.(range_fieldName), type_fieldName) && ...
               ~isempty(fieldnames(KS_summary.(range_fieldName).(type_fieldName)))
                mean_ks_by_range(i, j) = KS_summary.(range_fieldName).(type_fieldName).mean;
                median_ks_by_range(i, j) = KS_summary.(range_fieldName).(type_fieldName).median;
                std_ks_by_range(i, j) = KS_summary.(range_fieldName).(type_fieldName).std;
                mode_ks_by_range(i, j) = KS_summary.(range_fieldName).(type_fieldName).mode;
            else
                mean_ks_by_range(i, j) = NaN;
                median_ks_by_range(i, j) = NaN;
                std_ks_by_range(i, j) = NaN;
                mode_ks_by_range(i, j) = NaN;
            end
        end
    end

    figure('Name', 'K-S Statistic vs. Kriging Range by Type');
    for i = 1:num_types
        subplot(num_types, 1, i);
        hold on;
        
        type_fieldName = type_names{i};
        
        if ~all(isnan(mean_ks_by_range(i, :)))
            h_mean = plot(range_values, mean_ks_by_range(i, :), 'o-', 'Color', 'b', 'LineWidth', 2);
            errorbar(range_values, mean_ks_by_range(i, :), std_ks_by_range(i, :), 'Color', 'b', 'CapSize', 0);
            h_median = plot(range_values, median_ks_by_range(i, :), 's-', 'Color', 'r', 'LineWidth', 2);
            h_mode = plot(range_values, mode_ks_by_range(i, :), 'x--', 'Color', 'k', 'LineWidth', 2);
            
            title(sprintf('K-S Statistic vs. Kriging Range for %s', type_fieldName));
            xlabel('Kriging Range (m)');
            ylabel('K-S Statistic (D)');
            
            legend([h_mean, h_median, h_mode], {'Mean', 'Median', 'Mode'}, 'Location', 'best');
            grid on;
        else
            title(sprintf('No Data Available for %s', type_fieldName));
        end
        
        hold off;
    end
    sgtitle('K-S Test Performance by Kriging Range and Gear Type');
end

% --- Step 11: Export K-S Values ---
fprintf('\n--- Exporting K-S values to Excel file ---\n');
timestamp = datestr(now, 'mmdd_HHMMSS');
output_filename_ks = sprintf('B02_KS-Test_%s.xlsx', timestamp);

for i = 1:num_types
    type_fieldName = type_names{i};
    current_L = unique_L(i);
    sheet_name = sprintf('%s_L=%.2f', type_fieldName, current_L);
    
    num_ranges = length(range_values);
    mean_vals = zeros(num_ranges, 1);
    std_vals = zeros(num_ranges, 1);
    median_vals = zeros(num_ranges, 1);
    mode_vals = zeros(num_ranges, 1);
    hdi_lower_vals = zeros(num_ranges, 1);
    hdi_upper_vals = zeros(num_ranges, 1);
    individual_values = zeros(num_ranges, n_geosimu);
    
    for j = 1:num_ranges
        range_fieldName = sprintf('range_%d', range_values(j));
        
        if isfield(KS_summary.(range_fieldName), type_fieldName) && ...
           ~isempty(fieldnames(KS_summary.(range_fieldName).(type_fieldName)))
            
            mean_vals(j) = KS_summary.(range_fieldName).(type_fieldName).mean;
            std_vals(j) = KS_summary.(range_fieldName).(type_fieldName).std;
            median_vals(j) = KS_summary.(range_fieldName).(type_fieldName).median;
            mode_vals(j) = KS_summary.(range_fieldName).(type_fieldName).mode;
            hdi_lower_vals(j) = KS_summary.(range_fieldName).(type_fieldName).hdi_lower;
            hdi_upper_vals(j) = KS_summary.(range_fieldName).(type_fieldName).hdi_upper;
            individual_values(j, :) = KS_results.(range_fieldName).(type_fieldName);
        else
            mean_vals(j) = NaN;
            std_vals(j) = NaN;
            median_vals(j) = NaN;
            mode_vals(j) = NaN;
            hdi_lower_vals(j) = NaN;
            hdi_upper_vals(j) = NaN;
            individual_values(j, :) = NaN;
        end
    end
    
    run_names = arrayfun(@(x) sprintf('value%d', x), 1:n_geosimu, 'UniformOutput', false);
    ks_table = array2table([mean_vals, std_vals, median_vals, mode_vals, hdi_lower_vals, hdi_upper_vals, individual_values], ...
        'VariableNames', [{'mean', 'std', 'median', 'mode', 'hdi_lower', 'hdi_upper'}, run_names]);
    ks_table.range = range_values'; 
    ks_table = movevars(ks_table, 'range', 'Before', 'mean');
    
    writetable(ks_table, output_filename_ks, 'Sheet', sheet_name);
    
    fprintf('  Exported sheet: %s\n', sheet_name);
end
fprintf('\nSuccessfully exported all K-S test data to: %s\n', output_filename_ks);
%% --- End of Script ---
toc;