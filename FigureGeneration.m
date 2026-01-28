% 1. Setup paths and file grouping
folderPath = 'output'; 
files = dir(fullfile(folderPath, '*.fig'));
groups = containers.Map('KeyType', 'double', 'ValueType', 'any');

for k = 1:length(files)
    filename = files(k).name;
    tokens = regexp(filename, '(\d+)\s*Units', 'tokens');
    test_tokens = regexp(filename, 'Test\s*(\d+)', 'tokens');
    if ~isempty(tokens)
        conc = str2double(tokens{1}{1});
        testNum = 0;
        if ~isempty(test_tokens), testNum = str2double(test_tokens{1}{1}); end
        fileInfo = struct('name', filename, 'testNum', testNum);
        if isKey(groups, conc), groups(conc) = [groups(conc), fileInfo];
        else, groups(conc) = fileInfo; end
    end
end

% 2. Process each Concentration Group
concentrations = keys(groups);
responseResults = []; 

for k = 1:length(concentrations)
    conc = concentrations{k};
    fileInfos = groups(conc);
    [~, idx] = sort([fileInfos.testNum]);
    fileList = {fileInfos(idx).name};
    
    % First formatting pass: find unified span
    maxSpan = 0;
    globalXMax = 410; 
    for m = 1:length(fileList)
        tempFig = openfig(fullfile(folderPath, fileList{m}), 'invisible');
        ax_orig = gca(tempFig);
        lines = findobj(ax_orig, 'Type', 'line');
        for d = 1:length(lines)
            yData = lines(d).YData;
            xData = lines(d).XData;
            calcMask = xData >= 50 & xData <= 100;
            if sum(calcMask) > 2
                p = polyfit(xData(calcMask), yData(calcMask), 1);
                yAt400 = polyval(p, 400);
                allPoints = [yData, yAt400];
            else, allPoints = yData; 
            end
            maxSpan = max(maxSpan, max(allPoints) - min(allPoints));
        end
        close(tempFig);
    end
    unifiedSpan = maxSpan * 1.35; % Padding for labels/text

    % Second formatting pass: analyze and plot charts
    f = figure('Name', sprintf('%d Units DMC Group', conc), 'NumberTitle', 'off', 'Color', 'w');
    t = tiledlayout(f, 'flow', 'TileSpacing', 'loose', 'Padding', 'compact'); 
    title(t, sprintf('Concentration: %d Units DMC', conc), 'FontSize', 14, 'FontWeight', 'bold');

    for m = 1:length(fileList)
        tempFig = openfig(fullfile(folderPath, fileList{m}), 'invisible');
        ax_old = gca(tempFig);
        ax = nexttile(t);
        hold(ax, 'on');
        copyobj(allchild(ax_old), ax);
        
        dataLines = findobj(ax, 'Type', 'line');
        mainLine = []; maxPts = 0;
        for d = 1:length(dataLines)
            if length(dataLines(d).XData) > maxPts
                maxPts = length(dataLines(d).XData); mainLine = dataLines(d);
            end
        end

        if ~isempty(mainLine)
            xVals = mainLine.XData(:); yVals = mainLine.YData(:);
            validIdx = ~isnan(xVals) & ~isnan(yVals);
            xVals = xVals(validIdx); yVals = yVals(validIdx);

            calcMask = xVals >= 50 & xVals <= 100;
            if sum(calcMask) > 2
                p = polyfit(xVals(calcMask), yVals(calcMask), 1);
                % Project trendline to 410s
                plot(ax, [0, 410], polyval(p, [0, 410]), 'b--', 'LineWidth', 1.2); 

                targetT = 400;
                if max(xVals) >= targetT
                    r_final = interp1(xVals, yVals, targetT);
                    trendVal400 = polyval(p, targetT); % This is your new R_initial
                    
                    % Visual Deviation Line
                    plot(ax, [targetT targetT], [r_final trendVal400], '--', 'Color', [0.4 0.4 0.4], 'LineWidth', 1.2);
                    
                    if trendVal400 ~= 0
                        % UPDATED CALCULATION: (R_final - R_trendline) / R_trendline
                        sensorResp = ((r_final - trendVal400) / trendVal400) * 100;
                        
                        midPoint = (max([yVals; trendVal400]) + min([yVals; trendVal400])) / 2;
                        localYLim = [midPoint - unifiedSpan/2, midPoint + unifiedSpan/2];
                        ylim(ax, localYLim);
                        
                        text(ax, targetT, localYLim(2) - (unifiedSpan*0.1), ...
                             sprintf('Resp: %.1f%%', sensorResp), 'FontSize', 8, ...
                             'FontWeight', 'bold', 'Color', 'r', 'HorizontalAlignment', 'right');
                        
                        responseResults = [responseResults; conc, sensorResp, abs(sensorResp)];
                    end
                end
            end
        end

        [~, nameNoExt] = fileparts(fileList{m});
        title(ax, strrep(nameNoExt, '_', '\_'), 'Interpreter', 'none', 'FontSize', 9);
        xlabel(ax, 'Time (s)', 'FontSize', 9);
        ylabel(ax, 'Resistance (\Omega)', 'FontSize', 9);
        xlim(ax, [0, globalXMax]);
        grid(ax, 'on');
        set(ax, 'PlotBoxAspectRatio', [1 1 1], 'Box', 'on');
        hold(ax, 'off');
        close(tempFig);
    end
end

% Averages Table
if ~isempty(responseResults)
    uniqueConcs = cell2mat(keys(groups));
    tableData = [];
    for i = 1:length(uniqueConcs)
        c = uniqueConcs(i);
        subset = responseResults(responseResults(:,1) == c, :);
        if ~isempty(subset)
            tableData = [tableData; c, mean(subset(:, 2)), mean(subset(:, 3))];
        end
    end
    [~, sortIdx] = sort(tableData(:,1));
    tableData = tableData(sortIdx, :);
    figTable = figure('Name', 'Summary Table', 'NumberTitle', 'off', 'Position', [200, 200, 500, 300], 'Color', 'w');
    uitable(figTable, 'Data', tableData, 'ColumnName', {'Conc (Units)', 'Avg Resp (%)', 'Avg Abs Resp (%)'}, ...
            'RowName', [], 'Units', 'normalized', 'Position', [0.05 0.05 0.9 0.9]); 
end