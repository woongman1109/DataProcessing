% ============================================================
%  MaskedExpPseudoVoigt_Quad
%  진짜 피크(pG): Pseudo-Voigt (A, mean, FWHM, eta 자유)
%  배경 보조(pGB): Pseudo-Voigt 형태이나 eta=0 고정 → 순수 Gaussian
%  fittype/시각화: makePVExpFittype.m, PV_varargin.m 사용
%  파라미터 배치: [b1 b2 b3, a1 m1 w1 e1, a2 m2 w2 e2, ...]
% ============================================================

% ---- 경로 설정 ----
addpath('..');
addpath('D:\DATA_OSL\TWYoon\Operando Hanyang_raw data\20260605_opHY_GIWAXS\results');
addpath('D:\DATA_OSL\TWYoon\Operando Hanyang_raw data\20260726_opHY_GIWAXS\results');
% -------------------

%%
% file load
clear
clc

dataName = "EG_2_1Dplotstack_qz";
paramFile = 'param_movingBounds_PV_EG_2_qz_forfit.m';

fileName = sprintf('%s.csv', dataName);
data = readmatrix(fileName);
q = data(:,1);
I = data(:,2:end);
clear data;
N = size(I,2);
%% accumulation
accum = 5;
exp_time = 6;
Na = N/accum;
Ia = zeros(length(q),Na);
Itemp = zeros(length(q),accum);
for ii = 1:Na
    for jj = 1:accum
        temp = I(:,((ii-1)*accum)+jj);
        Itemp(:,jj) = temp;
        disp(((ii-1)*accum)+jj);
    end
    Ia(:,ii) = median(Itemp,2,'omitnan');
end
   
%% plot
figure(1);
plot(q,Ia(:,Na));
%% q del
qdel = find(q>0.35 & q<2.4);
qs = q(qdel);
Is = Ia(qdel,:);

figure(1);
plot(qs,Is(:,Na));

%%
targ = 20;
x = qs;
y = Is(:,targ);

% parameter 파일 불러오기
run(paramFile);

% fittype (배경 전용 0 / 진짜 피크 + pGB들)
EqnBkg = makePVExpFittype(0);             % 배경만
Eqn    = makePVExpFittype(nPeak + nPGB);  % 진짜 피크 + pGB (nPGB개)

% 가우시안 피크 영역 가중치 (모든 피크 주변 부스트)
weights = ones(size(x));
gauss_region = false(size(x));
for k = 1:nPeak
    gauss_region = gauss_region | ...
        (x > pG_mat(k,2) - weight_region_ratio*pG_mat(k,3) & x < pG_mat(k,2) + weight_region_ratio*pG_mat(k,3));
end
weights(gauss_region) = 10;

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
exb = expBKG(x,pB(1),pB(2),pB(3));
gb  = PV_varargin(x, pG_arr);
pGB = PV_varargin(x, pGB_arr);
G = exb + gb + pGB;

clf;
figure(1);
plot(x,y,'-ok'); hold on
plot(x,exb); hold on
plot(x,gb); hold on
plot(x,pGB); hold on
plot(x,G); hold off
legend('raw','exb','gb','pGB','G','Location','best');

%%
% ------ y축 범위 고정 ----- %
y_max_all = max(Is(Is > 0), [], 'omitnan');

% 파라미터 파일 재확인 (수동 피팅용)
clear pG_absLB_arr pG_absUB_arr TAIL_W TAIL_CAP TAIL_SMOOTH_N FINAL_CAP TAIL_Q BKG_HARDMASK
run(paramFile);

if ~exist('pG_absLB_arr', 'var'), pG_absLB_arr = -Inf(1, 4*nPeak); end
if ~exist('pG_absUB_arr', 'var'), pG_absUB_arr =  Inf(1, 4*nPeak); end
if ~exist('TAIL_W', 'var'),        TAIL_W = [];        end   % [] = 기존 제곱 가중치 그대로
if ~exist('TAIL_CAP', 'var'),      TAIL_CAP = false;   end
if ~exist('TAIL_SMOOTH_N', 'var'), TAIL_SMOOTH_N = 9;  end
if ~exist('BKG_HARDMASK', 'var'),  BKG_HARDMASK = zeros(0, 2);  end   % 없으면 하드 마스크 없음

% ------- Fit interval 설정 ------- %
idx = unique([1:10:240, 240:2:360, 360:10:Na]);
% idx = 1:5:Na;

parameter = zeros(numel(idx), 3 + 4*(nPeak + nPGB));
j = 0;
for ii = idx
    j = j+1;
    y     = Is(:,ii);
    y_log = log(y);

    % --- 마스킹(Masking) 조건 설정 ---
    mask1 = (y == 0);                               % 1. 데이터가 0인 점 
    y_temp = y;                                     % 2. ----------------
    y_temp(mask1) = NaN;                            % 2-1. 0인 점들을 임시로 NaN 처리
    y_bridge = fillmissing(y_temp, 'linear');       % 2-2. 0으로 뻥 뚫린 구간을 양옆 정상 데이터 기준으로 직선을 그어 메꿈 (가상의 다리)
                                                    % 이렇게 하면 중간에 툭 튀는 점도 가상 기준선(약 400 근처)과 비교당하게 됩니다.
    local_ref = movmedian(y_bridge, window_size);   % 3. 메꿔진 가상의 궤도를 바탕으로 이동 중간값 계산 (omitnan 필요 없음)   
    mask2 = (y <= 0.9 * local_ref);                 % 4. 실제 데이터(y)가 정상 궤도(local_ref) 대비 90% 이하면 제외
    
    % 최종적으로 피팅에서 제외할 인덱스
    exclude_idx = mask1 | mask2 | (y <= 0) | ~isfinite(y_log);
    % --------------------------------

    % =========================================================
    %  Step 1 : 피크 영역을 가린 채 배경(expBKG)만 피팅
    % =========================================================

    % 현재 프레임의 초기 피크 위치·폭을 이용해 피크 구역 마스킹
    
    %{
    peak_centers = pG_mat(:,2).';
    peak_fwhms   = pG_mat(:,3).';
    %}

    % %{
    if ii == idx(1)
        ig_pG = pG_mat;
    else
        ig_pG = reshape(parameter(j-1, 4:3+4*nPeak), 4, nPeak).';   % k → j
    end
    peak_centers = ig_pG(:,2).';
    peak_fwhms   = ig_pG(:,3).';
    
    [lbG_arr, ubG_arr] = bounds_from_ig(ig_pG, pG_ampLBratio, pG_ampUBratio, ...
                                         pG_meanLBdelta, pG_meanUBdelta, ...
                                         pG_fwhmLBdelta, pG_fwhmUBdelta, ...
                                     pG_etaLB, pG_etaUB);
    %}

    peak_mask = false(size(x));
    for pk_idx = 1:numel(peak_centers)
        half_range = peak_fwhms(pk_idx) * NOISE_MASK_FACTOR;
        peak_mask  = peak_mask | ...
            (x >= peak_centers(pk_idx) - half_range & ...
             x <= peak_centers(pk_idx) + half_range);
    end

    bkg_fit_mask = ~peak_mask & ~exclude_idx;

    % ── ForcedUnmask: 데이터 양끝 일정 비율은 강제로 배경 피팅에 포함 ──
    % (단, exclude_idx로 걸린 진짜 불량점은 여전히 제외)
    forced_idx = (x <= ForcedUnmask_head) | (x >= ForcedUnmask_tail);
    bkg_fit_mask = (bkg_fit_mask | forced_idx) & ~exclude_idx;
    
    % ── ★ 하드 마스크: 지정 구간은 무조건 Step 1 배경 피팅에서 제외 (ForcedUnmask보다 우선) ──
    hard_idx = false(size(x));
    for hm = 1:size(BKG_HARDMASK, 1)
        hard_idx = hard_idx | (x >= BKG_HARDMASK(hm,1) & x <= BKG_HARDMASK(hm,2));
    end
    bkg_fit_mask = bkg_fit_mask & ~hard_idx;
    % ───────────────────────────────────────────────

    if sum(bkg_fit_mask) < 5          % 배경 포인트 부족하면 불량점·하드 마스크만 적용
        bkg_fit_mask = ~exclude_idx & ~hard_idx;
    end
    x_bkg     = x(bkg_fit_mask);
    y_bkg     = y(bkg_fit_mask);
    y_bkg_log = log(y_bkg);



    % 로그 도메인 뒤쪽 꼬리 편향 보정: 큰 값(앞쪽)에 가중치 부여
    w_bkg = power(y_bkg / max(y_bkg),2);
    if ~isempty(TAIL_W)
        w_bkg(x_bkg >= ForcedUnmask_tail) = TAIL_W;   % 끝부분은 제곱 가중치 대신 고정 가중치
    end

    try
        FitBkg = fit(x_bkg, y_bkg_log, EqnBkg, ...
            'Start', pB, ...
            'Lower', lb_bkg, 'Upper', ub_bkg, ...
            'Robust', 'LAR', ...
            'Weights', w_bkg);
        pBf = coeffvalues(FitBkg);
    catch ME_bkg
        warning('Frame %d StepB(1) failed (%s). Using initial params.', ii, ME_bkg.message);
        pBf = pB; 
    end

    % ── 끝부분 상한 보정: Step1 배경이 끝부분 smooth 데이터를 넘지 않게 b3를 내림 ──
    if TAIL_CAP
        tail = (x >= ForcedUnmask_tail) & ~exclude_idx;
        if nnz(tail) >= 3
            y_tail_ref = movmedian(y(tail), min(TAIL_SMOOTH_N, nnz(tail)));   % 끝부분 점들만으로 smooth
            exb_tail   = expBKG(x(tail), pBf(1), pBf(2), pBf(3));
            excess     = max(exb_tail - y_tail_ref);
            if excess > 0
                pBf(3) = pBf(3) - excess;   % 넘친 최대량만큼 상수항을 내림
            end
        end
    end

    % =========================================================
    %  Step 2 : 배경 파라미터 tight bounds → Gaussian 피팅
    % =========================================================
    m = BKG_MARGIN;

    % 음수 파라미터(b처럼 지수에 음수가 올 수 있음)를 고려한 bounds 계산
    bkg_vals  = pBf;
    lb2_bkg   = zeros(1,3);
    ub2_bkg   = zeros(1,3);
    for bi = 1:3
        v = bkg_vals(bi);
        if v > 0
            lb2_bkg(bi) = v * (1 - m);
            ub2_bkg(bi) = v * (1 + m);
        elseif v < 0
            lb2_bkg(bi) = v * (1 + m);   % 더 음수 쪽
            ub2_bkg(bi) = v * (1 - m);   % 덜 음수 쪽
        else
            lb2_bkg(bi) = -0.01;
            ub2_bkg(bi) =  0.01;
        end
    end

    % ── ★ pG 절대 경계: movingBounds(및 2-pass) 창을 절대 범위로 잘라냄 ──
    lbG_arr = max(lbG_arr, pG_absLB_arr);
    ubG_arr = min(ubG_arr, pG_absUB_arr);
    bad = lbG_arr > ubG_arr;                  % 창 전체가 절대 범위 밖으로 나간 경우
    if any(bad)
        lbG_arr(bad) = min(lbG_arr(bad), pG_absUB_arr(bad));   % 가까운 절대 경계에 고정
        ubG_arr(bad) = lbG_arr(bad);
        warning('Frame %d: pG 파라미터 %d개가 절대 경계에 고정됨', ii, nnz(bad));
    end
    ig_flat = min(max(reshape(ig_pG.', 1, []), lbG_arr), ubG_arr);   % 초기값도 창 안으로
    ig_pG   = reshape(ig_flat, 4, []).';

    
    % Step1 이후 생성된 pBf 및 bound 업데이트
    ig_pG_arr = reshape(ig_pG.', 1, []);
    initialparam2 = [pBf, ig_pG_arr, pGB_arr];
    lb2 = [lb2_bkg, lbG_arr, lbGB_arr];
    ub2 = [ub2_bkg, ubG_arr, ubGB_arr];

    try
        IS = fit(x, y_log, Eqn, ...
            'Start', initialparam2, ...
            'Lower', lb2, 'Upper', ub2, ...
            'Robust', 'LAR', ...
            'Exclude', exclude_idx, ...
            'Weights', weights);

    catch ME_full
         % StepB(2) 실패 시 배경 tight bounds 없이 폴백
        warning('Frame %d StepB(2) failed (%s). Falling back to single-step.', ii, ME_full.message);
        lb_fb = [lb_bkg, lbG_arr, lbGB_arr];
        ub_fb = [ub_bkg, ubG_arr, ubGB_arr];
        IS = fit(x, y_log, Eqn, ...
            'Start', [pB, pG_arr, pGB_arr], ...
            'Lower', lb_fb, 'Upper', ub_fb, ...
            'Robust', 'LAR', ...
            'Exclude', exclude_idx, ...
            'Weights', weights);
    end

    ISp = coeffvalues(IS);
    parameter(j,:) = ISp;

    % ---- 시각화 ----
    exb    = expBKG(x, ISp(1), ISp(2), ISp(3));
    gb_pG  = PV_varargin(x, ISp(4 : 3+4*nPeak));       % 진짜 피크만 (pGB 제외, 피크당 4param)
    gb_pGB = PV_varargin(x, ISp(3+4*nPeak+1 : end));   % pGB 전부 (nPGB개, 피크당 4param)
    gb     = gb_pG + gb_pGB;                        % 전체 피크 합
    G      = exb + gb;                              % 최종 (배경+전체)

    figure(2);
    y_plot = y;
    y_plot(mask1) = NaN;
    plot(x, y_plot, '-k'); hold on
    y_lim_patch = [0, y_max_all*1.1];
    for pk_idx = 1:numel(peak_centers)
        half_range = peak_fwhms(pk_idx) * NOISE_MASK_FACTOR;
        x_lo = peak_centers(pk_idx) - half_range;
        x_hi = peak_centers(pk_idx) + half_range;
        patch([x_lo x_hi x_hi x_lo], ...
              [y_lim_patch(1) y_lim_patch(1) y_lim_patch(2) y_lim_patch(2)], ...
              [0.8 0.8 1.0], ...        % 연한 파란색
              'FaceAlpha', 0.25, ...
              'EdgeColor', 'none');
    end

    for hm = 1:size(BKG_HARDMASK, 1)          % 하드 마스크 구간 (회색 띠)
        patch([BKG_HARDMASK(hm,1) BKG_HARDMASK(hm,2) BKG_HARDMASK(hm,2) BKG_HARDMASK(hm,1)], ...
              [y_lim_patch(1) y_lim_patch(1) y_lim_patch(2) y_lim_patch(2)], ...
              [0.5 0.5 0.5], 'FaceAlpha', 0.15, 'EdgeColor', 'none');
    end
    
    plot(x(~exclude_idx), y(~exclude_idx), 'ok', 'MarkerFaceColor', 'k');
    plot(x(exclude_idx),  y(exclude_idx),  'xr', 'MarkerSize', 8, 'LineWidth', 1.5);
    plot(x(bkg_fit_mask), y(bkg_fit_mask), 'b.', 'MarkerSize', 20);  % 배경 피팅에 실제 사용된 점
    exb_step1 = expBKG(x, pBf(1), pBf(2), pBf(3));
    plot(x, exb_step1, '--', 'Color', [1 0.5 0], 'LineWidth', 1.2);  % Step1 배경
    plot(x, exb);
    plot(x, gb_pG,  'Color', [0 0.6 0], 'LineWidth', 1.5);          % pG만 합성 (초록)
    plot(x, gb_pGB, ':', 'Color', [0.5 0 0.5], 'LineWidth', 1.2);   % pGB 단독 (보라 점선)
    plot(x, gb, '--', 'Color', [0 0.2 0.7], 'LineWidth', 1.5);      % gb 단독
    plot(x, G, 'LineWidth', 1.5); hold off
    ylim([0, y_max_all*1.02]);
    title(sprintf('%s / %d [%.1f %%]',num2str(ii), Na, 100*ii/Na));

    % ── pB 피팅 결과 + 경계를 표로 표시 (오른쪽 위 모서리 정렬) ──
    delete(findall(gcf, 'Tag', 'pBtable'));
    ax = gca;
    pB_labels = {'expScale', 'slope', 'linearBG'};
    txt = sprintf('%-9s %9s %9s %9s\n', 'Param', 'lb', 'value', 'ub');
    txt = [txt sprintf('%s\n', repmat('-', 1, 39))];
    for pp = 1:3
        val = ISp(pp);  lo = lb_bkg(pp);  hi = ub_bkg(pp);
        span = hi - lo;  flag = '';
        if abs(val-lo) <= 0.01*span || abs(val-hi) <= 0.01*span
            flag = ' *';
        end
        txt = [txt sprintf('%-9s %9.4g %9.4g %9.4g%s\n', pB_labels{pp}, lo, val, hi, flag)];
    end
    text(ax, 0.98, 0.98, txt, ...
        'Units', 'normalized', ...              % 축 기준 0~1 좌표
        'HorizontalAlignment', 'right', ...     % 오른쪽 모서리 기준
        'VerticalAlignment', 'top', ...         % 위 모서리 기준
        'FontName', 'Courier New', ...
        'FontSize', 11, ...                     % 이제 키워도 안 넘침
        'BackgroundColor', 'w', ...
        'EdgeColor', 'k', ...
        'Margin', 4, ...
        'Tag', 'pBtable');
    
    % ── 피크 파라미터(pG + pGB) 표 표시 (왼쪽 위 모서리 정렬) ──
    delete(findall(gcf, 'Tag', 'pGtable'));
    % ISp 배치: [b1 b2 b3, a1 m1 w1 e1, a2 m2 w2 e2, ...]
    %   진짜 피크 nPeak개 뒤에 pGB nPGB개
    nTotalPk = nPeak + nPGB;
    txtP = sprintf('%-5s %8s %7s %7s %6s\n', 'Peak', 'Amp', 'q', 'FWHM', 'eta');
    txtP = [txtP sprintf('%s\n', repmat('-', 1, 37))];
    for pk = 1:nTotalPk
        base = 3 + 4*(pk-1);          % 이 피크의 첫 파라미터 위치
        A   = ISp(base+1);
        mu  = ISp(base+2);
        fw  = ISp(base+3);
        eta = ISp(base+4);
        if pk <= nPeak
            name = sprintf('pG%d', pk);
        else
            name = sprintf('pGB%d', pk - nPeak);   % 배경 보조 (pGB1, pGB2, ...)
        end
        txtP = [txtP sprintf('%-5s %8.3g %7.4f %7.4f %6.3f\n', name, A, mu, fw, eta)];
    end
    text(gca, 0.02, 0.98, txtP, ...
        'Units', 'normalized', ...
        'HorizontalAlignment', 'left', ...      % 왼쪽 모서리 기준
        'VerticalAlignment', 'top', ...         % 위 모서리 기준
        'FontName', 'Courier New', ...
        'FontSize', 10, ...
        'BackgroundColor', 'w', ...
        'EdgeColor', 'k', ...
        'Margin', 4, ...
        'Tag', 'pGtable');
end

fitSliderViewer(x, Is, idx, parameter, nPeak, nPGB, idx(:).*((exp_time*accum)/60));

%% Value plot (4x nPeak 배치: 행=지표, 열=피크)
% parameter 열: [b1 b2 b3, a1 m1 w1 e1, a2 m2 w2 e2, ...]
%   k번째 피크: amp=4k, mean=4k+1, FWHM=4k+2, eta=4k+3
nFrames = size(parameter,1);
times = idx(:) .* ((exp_time*accum)/60);
 
% --- 각 피크별 지표를 행렬로 추출 (열 = 피크) ---
Areaval = zeros(nFrames, nPeak);
Ival    = zeros(nFrames, nPeak);
qval    = zeros(nFrames, nPeak);
FWHMval = zeros(nFrames, nPeak);
for k = 1:nTotalPk
    base = 4*k;                         % k번째 피크 amp 위치
    for row = 1:nFrames
        Areaval(row,k) = sum(PV_varargin(x, parameter(row, base:base+3)));
    end
    Ival(:,k)    = parameter(:, base);      % amplitude
    qval(:,k)    = parameter(:, base+1);    % mean
    FWHMval(:,k) = parameter(:, base+2);    % FWHM
end
 
% --- smoothing (지표별로 피크 전체를 한 번에) ---
Asmooth    = zeros(nFrames, nTotalPk);
Ismooth    = zeros(nFrames, nTotalPk);
qsmooth    = zeros(nFrames, nTotalPk);
FWHMsmooth = zeros(nFrames, nTotalPk);
for k = 1:nTotalPk
    Asmooth(:,k)    = smooth(times, Areaval(:,k), 0.15, 'loess');
    Ismooth(:,k)    = smooth(times, Ival(:,k),    0.15, 'loess');
    qsmooth(:,k)    = smooth(times, qval(:,k),    0.15, 'loess');
    FWHMsmooth(:,k) = smooth(times, FWHMval(:,k), 0.15, 'loess');
end

col_raw_pG = [0 0.447 0.741];
col_sm_pG = [0.85 0.325 0.098];
col_raw_pGB = [0.85 0 0];
col_sm_pGB = [1 0.5 0.5];

raw_cols = cell(1, nTotalPk);
sm_cols = cell(1, nTotalPk);
pkNames = cell(1, nTotalPk);

for k = 1:nTotalPk
    if k <= nPeak
        raw_cols{k} = col_raw_pG;   sm_cols{k} = col_sm_pG;
        pkNames{k} = sprintf('pG%d', k);
    else
        raw_cols{k} = col_raw_pGB;   sm_cols{k} = col_sm_pGB;
        pkNames{k} = sprintf('pGB%d', k-nPeak);
    end
end

figure('Name', 'Value Analysis');
t1 = tiledlayout(4, nTotalPk, 'TileSpacing', 'compact', 'Padding', 'compact');
 
% Row 1: Area
for k = 1:nTotalPk
    nexttile;
    plot(times, Areaval(:,k), 'Color', raw_cols{k}); hold on; 
    plot(times, Asmooth(:,k), 'Color', sm_cols{k}); hold off
    axis tight; xlabel('time, min'); ylabel('Area'); title(sprintf('Area — Peak %s', pkNames{k}));
end
% Row 2: Peak Intensity
for k = 1:nTotalPk
    nexttile;
    plot(times, Ival(:,k), 'Color', raw_cols{k}); hold on; 
    plot(times, Ismooth(:,k), 'Color', sm_cols{k}); hold off
    axis tight; xlabel('time, min'); ylabel('I'); title(sprintf('Peak Intensity — Peak %s', pkNames{k}));
end
% Row 3: Q Position
for k = 1:nTotalPk
    nexttile;
    plot(times, qval(:,k), 'Color', raw_cols{k}); hold on; 
    plot(times, qsmooth(:,k), 'Color', sm_cols{k}); hold off
    axis tight; xlabel('time, min'); ylabel('q, A^{-1}'); title(sprintf('Q Position — Peak %s', pkNames{k}));
end
% Row 4: FWHM
for k = 1:nTotalPk
    nexttile;
    plot(times, FWHMval(:,k), 'Color', raw_cols{k}); hold on; 
    plot(times, FWHMsmooth(:,k), 'Color', sm_cols{k}); hold off
    axis tight; xlabel('time, min'); ylabel('FWHM, A^{-1}'); title(sprintf('FWHM — Peak %s', pkNames{k}));
end
 
title(t1, 'Calculated Values (Raw vs Smooth)');
 
%%
save parameter.mat parameter idx

% Save total fitted data as .xlsx file
tmpFN = strcat("fitted_", dataName, "_varInt_2");
fileName = strcat(tmpFN, ".xlsx");

% 시간축 + 실제 프레임 번호 (Sheet2)
xlswrite(fileName, {'FrameIdx','Time_min'}, "Sheet2", "A1");
xlswrite(fileName, [idx(:), times], "Sheet2", "A2");

% --- 출력 행렬 조립: 피크별 [Area Asm I Ism q qsm FWHM FWHMsm] 8열, 피크 순서로 ---
outMat = idx(:);                     % ★ 첫 열에 실제 프레임 번호
header  = {'FrameIdx'};              % ★ 헤더도 맞춰서 추가
for k = 1:nPeak
    outMat = [outMat, ...
        Areaval(:,k),    Asmooth(:,k), ...
        Ival(:,k),       Ismooth(:,k), ...
        qval(:,k),       qsmooth(:,k), ...
        FWHMval(:,k),    FWHMsmooth(:,k)];
    header = [header, ...
        {sprintf('Area_P%d',k),  sprintf('Area_sm_P%d',k), ...
         sprintf('I_P%d',k),     sprintf('I_sm_P%d',k), ...
         sprintf('q_P%d',k),     sprintf('q_sm_P%d',k), ...
         sprintf('FWHM_P%d',k),  sprintf('FWHM_sm_P%d',k)}];
end

% 헤더(1행) + 데이터(2행부터) 한 번에 기록
xlswrite(fileName, header, "Sheet1", "A1");
xlswrite(fileName, outMat, "Sheet1", "A2");

%%
% ===== [추가] pG + pGB 전체를 별도 파일로 저장 =====
tmpFN = strcat("fitted_", dataName, "_varInt_2");
fileName_all = strcat(tmpFN, "_withPGB.xlsx");
if isfile(fileName_all), delete(fileName_all); end   % 재실행 시 이전 열이 남아 섞이는 것 방지

% 시간축 + 실제 프레임 번호 (Sheet2) — 원본과 동일
xlswrite(fileName_all, {'FrameIdx','Time_min'}, "Sheet2", "A1");
xlswrite(fileName_all, [idx(:), times], "Sheet2", "A2");

% 피크별 [Area Asm I Ism q qsm FWHM FWHMsm] 8열: pG1~pG4 → pGB1~pGB2 순서
outMat_all = idx(:);
header_all = {'FrameIdx'};
for k = 1:nTotalPk
    if k <= nPeak
        tag = sprintf('P%d', k);             % 원본 파일과 같은 열 이름
    else
        tag = sprintf('PGB%d', k - nPeak);   % 배경 보조 피크
    end
    outMat_all = [outMat_all, ...
        Areaval(:,k),    Asmooth(:,k), ...
        Ival(:,k),       Ismooth(:,k), ...
        qval(:,k),       qsmooth(:,k), ...
        FWHMval(:,k),    FWHMsmooth(:,k)];
    header_all = [header_all, ...
        {['Area_' tag], ['Area_sm_' tag], ['I_' tag], ['I_sm_' tag], ...
         ['q_' tag],    ['q_sm_' tag],    ['FWHM_' tag], ['FWHM_sm_' tag]}];
end

xlswrite(fileName_all, header_all, "Sheet1", "A1");
xlswrite(fileName_all, outMat_all, "Sheet1", "A2");
% ===================================================

% ===== [추가] 뷰어용 시트: 전체 파라미터(Params) + 원 데이터(Raw) =====
pNames = {'b1', 'b2', 'b3'};
for k = 1:nTotalPk
    if k <= nPeak
        tag = sprintf('P%d', k);
    else
        tag = sprintf('PGB%d', k - nPeak);
    end
    pNames = [pNames, {['a_' tag], ['m_' tag], ['w_' tag], ['e_' tag]}];
end
writecell([{'FrameIdx'}, pNames], fileName_all, 'Sheet', 'Params', 'Range', 'A1');
writematrix([idx(:), parameter],  fileName_all, 'Sheet', 'Params', 'Range', 'A2');

rawHeader = [{'q'}, arrayfun(@(f) sprintf('F%d', f), idx, 'UniformOutput', false)];
writecell(rawHeader,              fileName_all, 'Sheet', 'Raw', 'Range', 'A1');
writematrix([x(:), Is(:, idx)],   fileName_all, 'Sheet', 'Raw', 'Range', 'A2');

%% 지금 결과 슬라이더로 보기
fitSliderViewer(x, Is, idx, parameter, nPeak, nPGB, idx(:).*((exp_time*accum)/60));

%% 다른 결과 fitted parameters를 바둑판식 plot으로 보기
plotFittedXlsx() % 실행 시 plot할 피팅 결과 xlsx 파일 선택할 창 열림

%% 다른 결과 슬라이더로 보기
fitSliderViewerXlsx()