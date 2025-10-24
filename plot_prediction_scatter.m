function plot_prediction_scatter(x_true, x_pred, x_all, is_log_scale)
% This function creates a styled scatter plot for predictive performance.
%
% INPUTS:
%   x_true       - Vector of true x-values.
%   x_pred       - Vector of predicted x-values.
%   x_all        - Vector of all possible x-values for the perfect fit line.
%   is_log_scale - Boolean (true/false) to set log scale on axes.

    % --- Define styling parameters ---
    point_color = [49, 130, 189] / 255; % Hex #6baed6
    point_alpha = 0.3;
    edge_width = 0.1;

    hold on;
    
    % --- Create the scatter plot with specified styling ---
    scatter(x_true, x_pred, 36, ...
        'MarkerFaceColor', point_color, ...
        'MarkerEdgeColor', point_color, ...
        'MarkerFaceAlpha', point_alpha, ...
        'LineWidth', edge_width);
        
    % --- Plot the perfect fit line ---
    plot(x_all, x_all, 'r:', 'LineWidth', 1);
    
    hold off;
    
    % --- Apply scaling and labels ---
    if is_log_scale
        set(gca, 'XScale', 'log', 'YScale', 'log');
        axis tight;
        title('(Log Scale)');
    else
        axis equal;
        axis tight;
    end
    
    grid on;
    xlabel('True x-value');
    ylabel('Predicted x-value');
end
