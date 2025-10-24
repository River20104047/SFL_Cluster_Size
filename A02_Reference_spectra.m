%% This is used to validate K-S method for estimating range parameters
% 2025/09/25 v01 Created by Zijiang Yang
% 2025/09/26 v02 Added K-S test between table columns
% 2025/09/26 v03 Added statistical summary of D-values
% 2025/09/26 v04 Added heatmap visualization for mean D-values
% 2025/09/26 v05 Added D_crit calculation and percentage summary/visualization
% 2025/09/26 v08 Optimized Section 3 to avoid redundant K-S calculations
% 2025/09/27 v09 Added functionality to export all results to Excel files
% 2025/09/27 v10 Added robustness check in Section 4 to prevent crashes on empty data
% 2025/09/27 v11 Added a waitbar with estimated time remaining for Section 3


%% Prepare workspace
% clc, clear, close all
tic

%% --- Section 1: Input and read Excel---
% Define the Excel filename
filename = "A02_EXP01 - pooled.xlsx";

% Define the sheet names (which are numbers)
range_values = [1 25:25:1000 1100:100:5000];

% Announce the start of the process
fprintf('Starting to read data from %s...\n', filename);

% Define the dredge width (m) for each row in the tables
L = [2.75, 9, 9, 2.75, 9, 9, 2.75, 9, 9, 2.75, 2.75, 9, 9, 2.75, 9, 2.75, 9, 2.75, 9, 9, 2.75]; 

% Initialize a structure to hold the tables
OriginalTables = struct();

% Loop through each sheet specified in range_values
for i = 1:length(range_values)

    % Get the current range value, which corresponds to the sheet name
    current_sheet_num = range_values(i);

    % Convert the numeric sheet name to a string for the readtable function
    sheet_name_str = num2str(current_sheet_num);

    % Create the dynamic field name for the structure (e.g., 'T1', 'T25', 'T50')
    field_name = ['T' sheet_name_str];

    % Read the table from the specified sheet and store it in the structure
    % using the dynamically created field name.
    try
        OriginalTables.(field_name) = readtable(filename, 'Sheet', sheet_name_str);
        fprintf('Successfully read sheet: %s into OriginalTables.%s\n', sheet_name_str, field_name);
    catch ME
        warning('Could not read sheet: %s. Error: %s', sheet_name_str, ME.message);
    end

end


%% --- Section 2: Filter Data by Gear Type ---

% 1. Find the unique elements in L to identify the different gear types
unique_L = unique(L);
num_types = length(unique_L);
fprintf('\nFound %d unique gear types with widths: %s (m).\n', num_types, num2str(unique_L));

% 2. & 3. Generate new structures containing tables filtered by gear type.
TypedTables = struct();
table_fields = fieldnames(OriginalTables); % Get all table names (T1, T25, etc.)

% Loop through each unique gear type to create filtered data sets
for i = 1:num_types
    current_L_value = unique_L(i);
    type_field_name = ['Type' num2str(i)]; % This will be 'Type1', 'Type2', ...
    
    % Find all row indices that correspond to the current gear type
    row_indices = find(L == current_L_value);
    
    fprintf('Processing %s (L = %.2f m), found in %d rows.\n', type_field_name, current_L_value, length(row_indices));
    
    % Initialize a sub-structure for this type (e.g., TypedTables.Type1)
    TypedTables.(type_field_name) = struct();
    
    % Loop through each table (T1, T25, etc.) in the OriginalTables structure
    if ~isempty(table_fields)
        for j = 1:length(table_fields)
            current_table_field = table_fields{j}; % Get the field name, e.g., 'T1'
            
            % Get the original table
            original_table = OriginalTables.(current_table_field);
            
            % Create the new sub-table by selecting only the relevant rows
            sub_table = original_table(row_indices, :);
            
            % Store the new, filtered table in the appropriate structure
            % e.g., TypedTables.Type1.T1 = sub_table;
            TypedTables.(type_field_name).(current_table_field) = sub_table;
        end
    end
end
fprintf('Data filtering complete.\n');

%% --- Section 3: K-S Test Between Table Columns (Optimized) ---
fprintf('\nStarting K-S test calculations (Optimized)...\n');

% Initialize a new structure to store the D-values
TypedDValues = struct();

% Get the names of the gear type fields ('Type1', 'Type2', etc.)
type_fields = fieldnames(TypedTables);

% --- Waitbar Initialization ---
% First, calculate the total number of comparisons for the waitbar
total_comparisons = 0;
for i = 1:length(type_fields)
    type_field_name = type_fields{i};
    num_tables_in_type = length(fieldnames(TypedTables.(type_field_name)));
    % For each type, we do n*(n+1)/2 comparisons due to the optimization
    total_comparisons = total_comparisons + (num_tables_in_type * (num_tables_in_type + 1) / 2);
end

comparison_counter = 0;
tic_ks = tic; % Start a timer specifically for this section
h_waitbar = waitbar(0, 'Starting K-S calculations...', 'Name', 'K-S Test Progress');


% Loop through each gear type
for i = 1:length(type_fields)
    type_field_name = type_fields{i};
    fprintf('--- Calculating for %s ---\n', type_field_name);
    
    % Initialize a sub-structure for this type (e.g., TypedDValues.Type1)
    TypedDValues.(type_field_name) = struct();
    
    % Get the names of all tables for the current type (T1, T5000, etc.)
    type_table_fields = fieldnames(TypedTables.(type_field_name));
    
    % Pre-initialize all sub-structures to allow for symmetric assignment
    for table_idx = 1:length(type_table_fields)
        table_name = type_table_fields{table_idx};
        TypedDValues.(type_field_name).(table_name) = struct();
    end
    
    % Loop through each 'reference' table
    if ~isempty(type_table_fields)
        for j = 1:length(type_table_fields)
            ref_table_name = type_table_fields{j};
            ref_table = TypedTables.(type_field_name).(ref_table_name);
            ref_data = table2array(ref_table(:, 2:end));
            num_ref_cols = size(ref_data, 2);
            
            % Loop through each 'comparison' table starting from the current
            % 'reference' table (k=j) to avoid redundant calculations.
            for k = j:length(type_table_fields)
                comp_table_name = type_table_fields{k};
                
                % --- Waitbar Update ---
                comparison_counter = comparison_counter + 1;
                elapsed_time = toc(tic_ks);
                fraction_complete = comparison_counter / total_comparisons;
                est_time_remaining = (elapsed_time / fraction_complete) - elapsed_time;
                time_str = datestr(seconds(est_time_remaining), 'MM:SS');
                waitbar_msg = sprintf('Comparing %s vs %s (%d/%d)\nEst. time remaining: %s',...
                                      ref_table_name, comp_table_name, comparison_counter, total_comparisons, time_str);
                waitbar(fraction_complete, h_waitbar, waitbar_msg);
                
                % --- Actual Calculation ---
                comp_table = TypedTables.(type_field_name).(comp_table_name);
                comp_data = table2array(comp_table(:, 2:end));
                num_comp_cols = size(comp_data, 2);
                
                % Initialize a matrix to store the D-values
                d_matrix = zeros(num_ref_cols, num_comp_cols);
                
                % Loop through columns of reference and comparison tables
                for col_ref = 1:num_ref_cols
                    for col_comp = 1:num_comp_cols
                        [~, ~, ks_stat] = kstest2(ref_data(:, col_ref), comp_data(:, col_comp));
                        d_matrix(col_ref, col_comp) = ks_stat;
                    end
                end
                
                % Store the D-matrix in the structure for (j, k)
                comparison_field_name_jk = ['vs_' comp_table_name];
                TypedDValues.(type_field_name).(ref_table_name).(comparison_field_name_jk) = d_matrix;
                
                % If not a self-comparison, also store the transposed
                % result in the symmetric position (k, j).
                if j ~= k
                    comparison_field_name_kj = ['vs_' ref_table_name];
                    TypedDValues.(type_field_name).(comp_table_name).(comparison_field_name_kj) = d_matrix';
                end
            end
        end
    end
end

close(h_waitbar); % Close the waitbar when done
fprintf('\nK-S test calculations complete.\n');

%% --- Section 4: Statistical Summary and Visualization ---
fprintf('\nCalculating statistical summary and generating plots...\n');

% Initialize a structure to hold the summary tables AND heatmap data for export
DValueStats = struct();
HeatmapData = struct(); % For storing heatmap data for export
alpha = 0.05; % Set significance level

% Loop through each gear type
for i = 1:length(type_fields)
    type_field_name = type_fields{i};
    fprintf('--- Summarizing for %s ---\n', type_field_name);
    
    % Get the list of tables for the current type
    table_labels = fieldnames(TypedTables.(type_field_name));

    % --- ROBUSTNESS CHECK: Skip this type if it has no data tables ---
    if isempty(table_labels)
        warning('No tables found for %s. Skipping summary and visualization.', type_field_name);
        continue; % Move to the next gear type
    end

    % --- D_crit Calculation ---
    % Get sample size (n) from the number of rows in the first table
    n = height(TypedTables.(type_field_name).(table_labels{1}));
    % For a two-sample test with n1=n2=n, D_crit = c(alpha) * sqrt(2/n)
    % For alpha=0.05, c(alpha) is approx 1.36
    D_crit = 1.36 * sqrt(2/n);
    fprintf('  Sample size (n) = %d, calculated D_crit at alpha=0.05 is %.4f\n', n, D_crit);

    % Initialize cell arrays to build the table row by row
    comparison_labels = {};
    mean_values = [];
    mode_values = [];
    std_values = [];
    q2_5_values = [];
    q97_5_values = [];
    percent_below_crit = [];

    % Get the names of the reference tables (e.g., 'T1', 'T5000')
    ref_table_fields = fieldnames(TypedDValues.(type_field_name));
    
    % Loop through each reference table to calculate stats
    if ~isempty(ref_table_fields)
        for j = 1:length(ref_table_fields)
            ref_table_name = ref_table_fields{j};

            % Get the names of the comparison fields (e.g., 'vs_T1', 'vs_T5000')
            comp_fields = fieldnames(TypedDValues.(type_field_name).(ref_table_name));
            
            % Loop through each comparison table
            for k = 1:length(comp_fields)
                comp_name = comp_fields{k}; 
                d_matrix = TypedDValues.(type_field_name).(ref_table_name).(comp_name);
                d_vector = d_matrix(:);

                % Calculate statistics
                comparison_labels{end+1, 1} = [ref_table_name '_' comp_name];
                mean_values(end+1, 1) = mean(d_vector);
                mode_values(end+1, 1) = mode(d_vector);
                std_values(end+1, 1) = std(d_vector);
                q2_5_values(end+1, 1) = quantile(d_vector, 0.025);
                q97_5_values(end+1, 1) = quantile(d_vector, 0.975);
                
                % Calculate percentage of D-values below D_crit
                percent_below_crit(end+1,1) = (sum(d_vector < D_crit) / numel(d_vector)) * 100;
            end
        end
    end

    % Create the summary table for the current type
    summary_table = table(mean_values, percent_below_crit, mode_values, std_values, q2_5_values, q97_5_values, ...
        'VariableNames', {'Mean', 'Percent_Below_Dcrit', 'Mode', 'StdDev', 'Quantile_2_5', 'Quantile_97_5'}, ...
        'RowNames', comparison_labels);

    DValueStats.(type_field_name) = summary_table;

    % --- VISUALIZATION ---
    num_tables = length(table_labels);
    mean_matrix = zeros(num_tables, num_tables);
    percent_matrix = zeros(num_tables, num_tables);
    
    % Populate matrices from the summary table for heatmaps
    for j = 1:height(summary_table)
        parts = strsplit(summary_table.Properties.RowNames{j}, '_vs_');
        row_idx = find(strcmp(table_labels, parts{1}));
        col_idx = find(strcmp(table_labels, parts{2}));
        if ~isempty(row_idx) && ~isempty(col_idx)
            mean_matrix(row_idx, col_idx) = summary_table.Mean(j);
            percent_matrix(row_idx, col_idx) = summary_table.Percent_Below_Dcrit(j);
        end
    end

    % Store the data for later export
    HeatmapData.(type_field_name).MeanMatrix = mean_matrix;
    HeatmapData.(type_field_name).PercentMatrix = percent_matrix;
    HeatmapData.(type_field_name).Labels = table_labels;
    
    % Create heatmap for MEAN D-Values
    figure;
    h1 = heatmap(table_labels, table_labels, mean_matrix);
    h1.Title = ['Mean K-S D-Values for ' strrep(type_field_name, '_', ' ')];
    h1.XLabel = 'Comparison Table';
    h1.YLabel = 'Reference Table';
    h1.Colormap = jet; % *** CHANGED FROM parula ***
    fprintf('  Generated mean D-value heatmap for %s.\n', type_field_name);
    
    % Create heatmap for PERCENT BELOW D_CRIT
    figure;
    h2 = heatmap(table_labels, table_labels, percent_matrix);
    h2.Title = {['Percent of D-Values < D_crit (' num2str(D_crit, '%.3f') ')'], ...
        ['for ' strrep(type_field_name, '_', ' ')]};
    h2.XLabel = 'Comparison Table';
    h2.YLabel = 'Reference Table';
    h2.Colormap = jet; % *** CHANGED FROM summer ***
    h2.ColorLimits = [0 100]; % Set limits from 0 to 100 for percentage
    fprintf('  Generated percentage heatmap for %s.\n', type_field_name);
end

%% --- Section 5: Export Results to Excel ---
fprintf('\nExporting results to Excel files...\n');

% Generate a timestamp string for unique filenames
timestamp = datestr(now, 'yyyymmdd_HHMMSS');

% --- Part 1: Export filtered data (TypedTables) ---
% Loop through each gear type and create a separate Excel file
for i = 1:length(type_fields)
    type_field_name = type_fields{i};
    
    % Construct the filename for this type
    export_filename_data = sprintf('Filtered_Data_%s_%s.xlsx', type_field_name, timestamp);
    fprintf('  Creating data file: %s\n', export_filename_data);
    
    % Get all table names for this type (T1, T25, etc.)
    type_table_fields = fieldnames(TypedTables.(type_field_name));
    
    % Loop through each table and write it to a new sheet in the file
    for j = 1:length(type_table_fields)
        table_name = type_table_fields{j};
        
        % Extract the number from the table name for the sheet name (e.g., 'T25' -> '25')
        sheet_name = erase(table_name, 'T');
        
        % Get the table data
        table_to_write = TypedTables.(type_field_name).(table_name);
        
        % Write the table to the specified sheet
        writetable(table_to_write, export_filename_data, 'Sheet', sheet_name);
    end
end

% --- Part 2: Export summary statistics and heatmap data ---
export_filename_summary = sprintf('Summary_Results_%s.xlsx', timestamp);
fprintf('  Creating summary file: %s\n', export_filename_summary);

for i = 1:length(type_fields)
    type_field_name = type_fields{i};
    
    % --- ROBUSTNESS CHECK: Only export if data for this type exists ---
    if ~isfield(DValueStats, type_field_name) || ~isfield(HeatmapData, type_field_name)
        fprintf('    - No summary data to export for %s.\n', type_field_name);
        continue;
    end
    
    % 1. Write the summary statistics table
    stats_table_to_write = DValueStats.(type_field_name);
    stats_sheet_name = sprintf('%s_Stats', type_field_name);
    writetable(stats_table_to_write, export_filename_summary, 'Sheet', stats_sheet_name, 'WriteRowNames', true);
    fprintf('    - Wrote %s statistics.\n', type_field_name);

    % 2. Write the Mean D-Value heatmap data
    mean_matrix = HeatmapData.(type_field_name).MeanMatrix;
    labels = HeatmapData.(type_field_name).Labels;
    mean_table = array2table(mean_matrix, 'VariableNames', labels, 'RowNames', labels);
    mean_sheet_name = sprintf('%s_Mean_Heatmap_Data', type_field_name);
    writetable(mean_table, export_filename_summary, 'Sheet', mean_sheet_name, 'WriteRowNames', true);
    fprintf('    - Wrote %s mean heatmap data.\n', type_field_name);

    % 3. Write the Percent Below D_crit heatmap data
    percent_matrix = HeatmapData.(type_field_name).PercentMatrix;
    percent_table = array2table(percent_matrix, 'VariableNames', labels, 'RowNames', labels);
    percent_sheet_name = sprintf('%s_Percent_Heatmap_Data', type_field_name);
    writetable(percent_table, export_filename_summary, 'Sheet', percent_sheet_name, 'WriteRowNames', true);
    fprintf('    - Wrote %s percentage heatmap data.\n', type_field_name);
end

fprintf('All exporting complete.\n');

fprintf('\nFull analysis complete.\n\n');
toc

% Display final summary tables
if isfield(DValueStats, 'Type1')
    disp('Displaying summary statistics for Type 1:');
    disp(DValueStats.Type1);
end

if isfield(DValueStats, 'Type2')
    disp('Displaying summary statistics for Type 2:');
    disp(DValueStats.Type2);
end