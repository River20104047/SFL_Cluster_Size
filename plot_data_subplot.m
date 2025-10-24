function plot_data_subplot(dataMatrix, plotTitle, zLabel)
    % This function creates a single scatter subplot for a given dataset.
    
    % Data Extraction
    x = dataMatrix(1, 2:end);
    y = dataMatrix(2:end, 1);
    Z = dataMatrix(2:end, 2:end);
    num_cols = size(Z, 2);

    % Define colormap and color limits based on column index
    colormap(gca, 'jet'); % Apply colormap to current axes
    cmap = colormap(gca);
    clims = [1, num_cols]; % Color limits are now based on index
    caxis(clims);

    % Visualization (with reversed loop)
    hold on;
    for i = num_cols:-1:1
        z_col = Z(:, i);
        color_value = i;
        normalized_color_val = (color_value - clims(1)) / (clims(2) - clims(1));
        color_idx = round(1 + normalized_color_val * (size(cmap, 1) - 1));
        color_idx = max(1, min(color_idx, size(cmap, 1)));
        currentColor = cmap(color_idx, :);
        
        plot(y, z_col, 'Color', currentColor, 'LineWidth', 0.1);
        scatter(y, z_col, 10, ...
            'MarkerFaceColor', currentColor, ...
            'MarkerEdgeColor', currentColor, ...
            'MarkerFaceAlpha', 0.5, ...
            'LineWidth', 0.1);
    end
    hold off;

    % Adjust plot aesthetics
    cb = colorbar;
    num_ticks = min(num_cols, 8); 
    tick_indices = round(linspace(1, num_cols, num_ticks));
    tick_x_values = x(tick_indices);
    cb.Ticks = tick_indices;
    cb.TickLabels = arrayfun(@(val) sprintf('%.2f', val), tick_x_values, 'UniformOutput', false);
    
    ylabel(cb, 'X-coordinate Value');
    xlabel('Y-coordinate');
    ylabel(zLabel); % Use passed-in Z-axis label
    title(plotTitle);
    
    grid off;
    set(gca, 'TickLength', [0 0]);
end
