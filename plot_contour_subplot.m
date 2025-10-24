function plot_contour_subplot(dataMatrix, plotTitle)
    % Extracts x, y, Z data and creates a styled contour plot.
    
    % Extract data components
    x = dataMatrix(1, 2:end);
    y = dataMatrix(2:end, 1);
    Z = dataMatrix(2:end, 2:end);
    
    % Create filled contour plot with swapped axes
    % Y-coordinates are now on the x-axis, X-coordinates are on the y-axis.
    contourf(y, x, Z, 'LineStyle', 'none'); 
    
    % Aesthetics
    colormap('jet');
    colorbar;
    axis equal; % Set axis aspect ratio to be equal
    set(gca, 'TickLength', [0 0]); % Turn off tick markers
    xlabel('Y-coordinate'); % Swapped label
    ylabel('X-coordinate'); % Swapped label
    title(plotTitle);
end
