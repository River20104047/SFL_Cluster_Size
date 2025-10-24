function plot_correlation_contour(x_values, corr_map, dataset_name, is_log_scale)
    % This function plots a contour map of correlation data, with an option
    % for log-scaled axes.
    
    % --- Define threshold and levels for contour plot ---
    threshold = 0.95;
    levels = linspace(threshold, 1, 10);

    % --- Visualize the resulting correlation map as a contour plot ---
    contourf(x_values, x_values, corr_map', levels, 'LineStyle', 'none');
    
    % --- Adjust plot appearance ---
    if is_log_scale
        set(gca, 'XScale', 'log', 'YScale', 'log');
        title_str = ['Corr(>0.95): ', dataset_name, ' vs Avg (Log)'];
    else
        title_str = ['Corr(>0.95): ', dataset_name, ' vs Avg'];
    end
    
    title(title_str);
    xlabel(['x-value of ', dataset_name]);
    ylabel('x-value of Average Dataset');
    axis equal;
    axis tight;
    colormap(sky); % Note: 'sky' is not a standard MATLAB colormap. Use 'parula' or 'jet' if it fails.
    colorbar;
    caxis([threshold 1]);
end