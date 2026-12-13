function plotFittedXlsx(xlsxFile)
% plotFittedXlsx  피팅 결과 xlsx를 읽어 메인 스크립트의 Value plot과 같은 그림을 그림
%
%   plotFittedXlsx('fitted_PEDOT_300mN_1_1Dplotstack_2_int5_withPGB.xlsx')
%   plotFittedXlsx()          % 인수 없이 부르면 파일 선택 창이 뜸
%
%   - 원본 파일(fitted_*.xlsx, pG만)과 _withPGB 파일 모두 사용 가능
%   - Sheet1: FrameIdx + 피크별 [Area Area_sm I I_sm q q_sm FWHM FWHM_sm]
%   - Sheet2: FrameIdx, Time_min  (x축 = Time_min)
%   - 열 이름으로 피크를 자동 인식: *_P1, *_P2 ... → pG / *_PGB1 ... → pGB
%   - smooth 값은 파일에 저장된 값을 그대로 사용 (다시 계산하지 않음)
%   - 색·배치·제목은 메인 스크립트 Value plot과 동일
%     (행 = Area / Peak Intensity / Q Position / FWHM, 열 = 피크)

    if nargin < 1 || isempty(xlsxFile)
        [f, p] = uigetfile({'*.xlsx', 'Excel 파일 (*.xlsx)'}, '피팅 결과 xlsx 선택');
        if isequal(f, 0), return; end
        xlsxFile = fullfile(p, f);
    end

    % --- Sheet1: 피크별 값 ---
    T = readtable(xlsxFile, 'Sheet', 'Sheet1', 'VariableNamingRule', 'preserve');
    if isempty(T) || width(T) < 9
        error(['%s 의 Sheet1이 비어 있거나 불완전합니다.\n' ...
               '(MATLAB 저장이 끝나기 전의 파일일 수 있습니다)'], xlsxFile);
    end
    vn = string(T.Properties.VariableNames);

    % --- Sheet2: 시간축 (없으면 FrameIdx로 대체) ---
    xlab = 'time, min';
    try
        T2    = readtable(xlsxFile, 'Sheet', 'Sheet2', 'VariableNamingRule', 'preserve');
        times = T2.Time_min;
    catch
        warning('Sheet2의 Time_min을 읽지 못해 FrameIdx를 x축으로 씁니다.');
        times = T.FrameIdx;
        xlab  = 'FrameIdx';
    end
    if numel(times) ~= height(T)
        error('Sheet1(%d행)과 Sheet2(%d행)의 프레임 수가 다릅니다.', height(T), numel(times));
    end

    % --- 피크 목록: 'Area_<tag>' 열에서 tag 추출 (Area_sm_ 제외), 파일 열 순서 유지 ---
    isArea   = startsWith(vn, "Area_") & ~startsWith(vn, "Area_sm_");
    tags     = extractAfter(vn(isArea), "Area_");      % 예: "P1" ... "P4", "PGB1", "PGB2"
    nTotalPk = numel(tags);
    if nTotalPk == 0
        error('Area_P* / Area_PGB* 열을 찾지 못했습니다.');
    end

    % --- 색·이름 (메인 스크립트와 동일) ---
    col_raw_pG  = [0 0.447 0.741];
    col_sm_pG   = [0.85 0.325 0.098];
    col_raw_pGB = [0.85 0 0];
    col_sm_pGB  = [1 0.5 0.5];

    raw_cols = cell(1, nTotalPk);
    sm_cols  = cell(1, nTotalPk);
    pkNames  = cell(1, nTotalPk);
    for k = 1:nTotalPk
        if startsWith(tags(k), "PGB")
            raw_cols{k} = col_raw_pGB;   sm_cols{k} = col_sm_pGB;
            pkNames{k}  = char("pGB" + extractAfter(tags(k), "PGB"));
        else
            raw_cols{k} = col_raw_pG;    sm_cols{k} = col_sm_pG;
            pkNames{k}  = char("pG" + extractAfter(tags(k), "P"));
        end
    end

    % --- 행별 설정: [raw 열 접두어, smooth 열 접두어, ylabel, 제목 형식] ---
    rowDef = { ...
        "Area_", "Area_sm_", 'Area',         'Area — Peak %s'; ...
        "I_",    "I_sm_",    'I',            'Peak Intensity — Peak %s'; ...
        "q_",    "q_sm_",    'q, A^{-1}',    'Q Position — Peak %s'; ...
        "FWHM_", "FWHM_sm_", 'FWHM, A^{-1}', 'FWHM — Peak %s'};

    % --- 그리기 (4 × nTotalPk, 행 = 지표, 열 = 피크) ---
    [~, fname] = fileparts(xlsxFile);
    figure('Name', ['Value Analysis — ' char(fname)]);
    t1 = tiledlayout(4, nTotalPk, 'TileSpacing', 'compact', 'Padding', 'compact');
    for r = 1:4
        for k = 1:nTotalPk
            rawVals = T.(char(rowDef{r,1} + tags(k)));
            smVals  = T.(char(rowDef{r,2} + tags(k)));
            nexttile;
            plot(times, rawVals, 'Color', raw_cols{k}); hold on;
            plot(times, smVals,  'Color', sm_cols{k});  hold off
            axis tight; xlabel(xlab); ylabel(rowDef{r,3});
            title(sprintf(rowDef{r,4}, pkNames{k}));
        end
    end
    title(t1, 'Calculated Values (Raw vs Smooth)');
end
