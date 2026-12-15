function fitSliderViewer(x, Is, idx, parameter, nPeak, nPGB, times)
% fitSliderViewer  피팅이 끝난 뒤, 픽셀(프레임)별 피팅 결과를 슬라이더로 넘겨보는 뷰어
%
%   fitSliderViewer(x, Is, idx, parameter, nPeak, nPGB)
%   fitSliderViewer(x, Is, idx, parameter, nPeak, nPGB, times)   % 제목에 시간(분)도 표시
%
%   메인 스크립트에서 피팅 루프가 끝난 뒤, 워크스페이스 변수를 그대로 넣으면 됩니다:
%     fitSliderViewer(x, Is, idx, parameter, nPeak, nPGB, idx(:).*((exp_time*accum)/60));
%   2-pass의 1차 결과를 보려면 parameter 자리에 parameter_pass1을 넣으세요.
%
%   조작
%     - 슬라이더 드래그     : 드래그하는 동안 즉시 갱신
%     - 마우스 휠           : 한 픽셀씩 이동 (창 위 어디서나)
%     - ← → 키              : 슬라이더를 한 번 클릭해 포커스를 준 뒤 사용
%     - 'log y' 체크        : y축 로그/선형 전환
%
%   속도
%     모든 픽셀의 곡선(배경, pG 개별·합, pGB 합, 전체)을 처음에 한꺼번에 계산해 두고,
%     슬라이더를 움직일 때는 이미 그려 둔 선의 YData만 바꿉니다(새로 plot하지 않음).
%     축 범위도 고정해 두어서 매번 다시 계산하지 않습니다.
%
%   모델 식은 makePVExpFittype과 같습니다 (다른 사용자 함수 없이 단독으로 동작):
%     배경 = b1·x^(-b2) + b3
%     PV  = e·L + (1-e)·G
%       G = a·exp( -(x-m)^2 / (√2·w/(2√(2 ln2)))^2 ),  L = a / (1 + ((x-m)/(w/2))^2)
%   parameter 배치: [b1 b2 b3, a1 m1 w1 e1, ..., (pG nPeak개), (pGB nPGB개)]

    % ---------- 입력 확인 ----------
    x    = x(:);
    nF   = numel(idx);
    nTot = nPeak + nPGB;
    if size(parameter, 1) ~= nF
        error('parameter 행 수(%d)와 idx 길이(%d)가 다릅니다.', size(parameter, 1), nF);
    end
    if size(parameter, 2) ~= 3 + 4*nTot
        error('parameter 열 수(%d)가 3+4*(nPeak+nPGB) = %d 와 다릅니다.', ...
              size(parameter, 2), 3 + 4*nTot);
    end
    if nargin < 7, times = []; end

    % ---------- 1) 모든 픽셀의 곡선을 미리 계산 ----------
    nq    = numel(x);
    Yraw  = Is(:, idx);
    Yraw(Yraw == 0) = NaN;                 % 0인 점은 끊어서 표시 (figure 2와 같은 처리)
    EXB   = zeros(nq, nF);                 % 배경
    PGk   = zeros(nq, nF, nPeak);          % pG 개별
    PGB   = zeros(nq, nF);                 % pGB 합
    for f = 1:nF
        p = parameter(f, :);
        EXB(:, f) = p(1) .* x.^(-p(2)) + p(3);
        for k = 1:nTot
            b  = 3 + 4*(k-1);
            pv = pvShape(x, p(b+1), p(b+2), p(b+3), p(b+4));
            if k <= nPeak
                PGk(:, f, k) = pv;
            else
                PGB(:, f) = PGB(:, f) + pv;
            end
        end
    end
    PGsum = sum(PGk, 3);                   % pG 합
    PKall = PGsum + PGB;                   % 전체 피크 합 (pG + pGB)
    GTOT  = EXB + PKall;                   % 최종 모델

    yTop = max([Yraw(:); GTOT(:)]) * 1.05;
    posY = Yraw(Yraw > 0);
    yBot = min(posY) * 0.8;                % 로그 축 하한

    % 피크 파라미터 표 문자열도 미리 만들어 둠
    txtAll = cell(1, nF);
    for f = 1:nF
        p = parameter(f, :);
        L = {sprintf('%-5s %8s %7s %7s %6s', 'Peak', 'Amp', 'q', 'FWHM', 'eta'), ...
             repmat('-', 1, 37)};
        for k = 1:nTot
            b = 3 + 4*(k-1);
            if k <= nPeak
                nm = sprintf('pG%d', k);
            else
                nm = sprintf('pGB%d', k - nPeak);
            end
            L{end+1} = sprintf('%-5s %8.3g %7.4f %7.4f %6.3f', nm, p(b+1), p(b+2), p(b+3), p(b+4)); %#ok<AGROW>
        end
        L{end+1} = ''; %#ok<AGROW>
        L{end+1} = sprintf('expScale %9.4g', p(1)); %#ok<AGROW>
        L{end+1} = sprintf('slope    %9.4g', p(2)); %#ok<AGROW>
        L{end+1} = sprintf('linearBG %9.4g', p(3)); %#ok<AGROW>
        txtAll{f} = L;
    end

    % ---------- 2) 그림과 선 객체는 한 번만 만듦 ----------
    fig = figure('Name', 'Fit viewer (slider)', 'Color', 'w', ...
                 'WindowScrollWheelFcn', @onWheel);
    ax  = axes('Parent', fig, 'Position', [0.07 0.20 0.62 0.72]);
    hold(ax, 'on');

    hRaw = plot(ax, x, Yraw(:, 1), '-k', 'LineWidth', 1.0);
    hExb = plot(ax, x, EXB(:, 1), 'Color', [0.85 0.325 0.098], 'LineWidth', 1.2);
    pkCol = lines(max(nPeak, 1));
    hPk  = gobjects(1, nPeak);
    for k = 1:nPeak
        hPk(k) = plot(ax, x, PGk(:, 1, k), 'Color', pkCol(k, :), 'LineWidth', 0.8);
    end
    hPGs = plot(ax, x, PGsum(:, 1), 'Color', [0 0.6 0], 'LineWidth', 1.5);           % pG 합 (초록)
    hPGB = plot(ax, x, PGB(:, 1), ':', 'Color', [0.5 0 0.5], 'LineWidth', 1.2);      % pGB 합 (보라 점선)
    hAll = plot(ax, x, PKall(:, 1), '--', 'Color', [0 0.2 0.7], 'LineWidth', 1.5);   % 전체 피크 (파랑 점선)
    hG   = plot(ax, x, GTOT(:, 1), 'Color', [0.85 0 0], 'LineWidth', 1.5);           % 최종 모델 (빨강)
    hold(ax, 'off');

    pkNames = arrayfun(@(k) sprintf('pG%d', k), 1:nPeak, 'UniformOutput', false);
    legend(ax, [hRaw, hExb, hPk, hPGs, hPGB, hAll, hG], ...
           [{'raw', 'background'}, pkNames, {'pG sum', 'pGB sum', 'all peaks', 'model'}], ...
           'Location', 'northeast', 'AutoUpdate', 'off');
    xlabel(ax, 'q, A^{-1}');  ylabel(ax, 'I');
    ax.XLim = [min(x), max(x)];
    ax.YLim = [0, yTop];                   % 축 범위 고정 → 갱신 때 다시 계산 안 함

    hTxt = uicontrol(fig, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.71 0.20 0.28 0.72], 'BackgroundColor', 'w', ...
        'HorizontalAlignment', 'left', 'FontName', 'Courier New', 'FontSize', 9, ...
        'String', txtAll{1});

    uicontrol(fig, 'Style', 'checkbox', 'String', 'log y', 'Units', 'normalized', ...
        'Position', [0.71 0.06 0.10 0.04], 'BackgroundColor', 'w', 'Callback', @onLog);

    if nF >= 2
        sld = uicontrol(fig, 'Style', 'slider', 'Units', 'normalized', ...
            'Position', [0.07 0.06 0.62 0.04], 'Min', 1, 'Max', nF, 'Value', 1, ...
            'SliderStep', [1/(nF-1), min(10/(nF-1), 1)], ...
            'Callback', @(s, ~) showFrame(round(s.Value)));
        addlistener(sld, 'ContinuousValueChange', @(s, ~) showFrame(round(s.Value)));  % 드래그 중 갱신
    else
        sld = [];
    end

    cur = 0;
    showFrame(1);

    % ---------- 중첩 함수 ----------
    function showFrame(f)
        f = min(max(f, 1), nF);
        if f == cur, return; end           % 같은 픽셀이면 다시 그리지 않음
        cur = f;
        set(hRaw, 'YData', Yraw(:, f));
        set(hExb, 'YData', EXB(:, f));
        for kk = 1:nPeak
            set(hPk(kk), 'YData', PGk(:, f, kk));
        end
        set(hPGs, 'YData', PGsum(:, f));
        set(hPGB, 'YData', PGB(:, f));
        set(hAll, 'YData', PKall(:, f));
        set(hG,   'YData', GTOT(:, f));
        set(hTxt, 'String', txtAll{f});
        if isempty(times)
            title(ax, sprintf('pixel %d / %d   (frame %d)', f, nF, idx(f)));
        else
            title(ax, sprintf('pixel %d / %d   (frame %d, %.1f min)', f, nF, idx(f), times(f)));
        end
        drawnow limitrate;                 % 드래그 중 화면 갱신 (과도한 갱신은 건너뜀)
    end

    function onWheel(~, evt)
        if isempty(sld), return; end
        fNew = min(max(cur + evt.VerticalScrollCount, 1), nF);
        sld.Value = fNew;
        showFrame(fNew);
    end

    function onLog(src, ~)
        if src.Value
            ax.YScale = 'log';     ax.YLim = [yBot, yTop];
        else
            ax.YScale = 'linear';  ax.YLim = [0, yTop];
        end
    end
end

function y = pvShape(x, a, m, w, e)
% makePVExpFittype의 Pseudo-Voigt 한 개 (FWHM 기준)
    s2 = (sqrt(2) * (w / (2*sqrt(2*log(2)))))^2;
    G  = a .* exp(-((x - m).^2) ./ s2);
    L  = a ./ (1 + ((x - m) ./ (w/2)).^2);
    y  = e .* L + (1 - e) .* G;
end
