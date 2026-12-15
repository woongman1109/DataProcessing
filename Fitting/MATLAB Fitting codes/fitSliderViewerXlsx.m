function fitSliderViewerXlsx(xlsxFile)
% fitSliderViewerXlsx  _withPGB xlsx 파일을 골라 픽셀별 피팅 결과를 슬라이더로 보는 뷰어
%
%   fitSliderViewerXlsx()          % 파일 선택 창이 뜸
%   fitSliderViewerXlsx('fitted_..._withPGB.xlsx')
%
%   필요한 시트 (메인 스크립트 저장 섹션에서 추가로 씀):
%     Params : FrameIdx, b1 b2 b3, 피크마다 a_<tag> m_<tag> w_<tag> e_<tag>
%              (<tag> = P1, P2, ... 진짜 피크 / PGB1, PGB2, ... 배경 보조)
%     Raw    : q, 이어서 피팅한 픽셀마다 원 데이터 한 열 (Params의 FrameIdx 순서)
%     Sheet2 : FrameIdx, Time_min  (있으면 제목에 시간 표시)
%
%   실제 그리기는 fitSliderViewer.m이 하므로, 두 파일을 같은 경로에 두세요.

    if nargin < 1 || isempty(xlsxFile)
        [f, p] = uigetfile({'*.xlsx', 'Excel 파일 (*.xlsx)'}, '피팅 결과 xlsx 선택 (_withPGB)');
        if isequal(f, 0), return; end
        xlsxFile = fullfile(p, f);
    end

    % --- 필요한 시트가 있는지 확인 ---
    sh = sheetnames(xlsxFile);
    if ~all(ismember(["Params", "Raw"], sh))
        error(['%s 에 Params/Raw 시트가 없습니다.\n' ...
               '뷰어용 시트를 저장하도록 바꾼 메인 스크립트로 다시 저장한 파일이 필요합니다.'], xlsxFile);
    end

    % --- Params: 전체 파라미터 ---
    P  = readtable(xlsxFile, 'Sheet', 'Params', 'VariableNamingRule', 'preserve');
    vn = string(P.Properties.VariableNames);
    if numel(vn) < 4 || ~isequal(vn(1:4), ["FrameIdx", "b1", "b2", "b3"])
        error('Params 시트의 열 이름이 예상과 다릅니다 (FrameIdx, b1, b2, b3, a_P1, ...).');
    end
    idx       = P.FrameIdx.';
    parameter = P{:, 2:end};
    aCols     = vn(startsWith(vn, "a_"));
    nPGB      = nnz(startsWith(aCols, "a_PGB"));
    nPeak     = numel(aCols) - nPGB;
    if size(parameter, 2) ~= 3 + 4*(nPeak + nPGB)
        error('Params 열 수(%d)가 3+4*(nPeak+nPGB) = %d 와 다릅니다.', ...
              size(parameter, 2), 3 + 4*(nPeak + nPGB));
    end

    % --- Raw: q + 픽셀별 원 데이터 ---
    R = readmatrix(xlsxFile, 'Sheet', 'Raw', 'NumHeaderLines', 1);
    x = R(:, 1);
    Y = R(:, 2:end);
    if size(Y, 2) ~= numel(idx)
        error('Raw 시트의 데이터 열 수(%d)와 Params의 픽셀 수(%d)가 다릅니다.', size(Y, 2), numel(idx));
    end
    Is = NaN(numel(x), max(idx));      % fitSliderViewer는 Is(:, idx)로 읽으므로 원래 열 번호에 배치
    Is(:, idx) = Y;

    % --- 시간축 (있으면) ---
    times = [];
    if ismember("Sheet2", sh)
        try
            T2 = readtable(xlsxFile, 'Sheet', 'Sheet2', 'VariableNamingRule', 'preserve');
            if height(T2) == numel(idx)
                times = T2.Time_min;
            end
        catch
        end
    end

    fitSliderViewer(x, Is, idx, parameter, nPeak, nPGB, times);
    [~, fname] = fileparts(xlsxFile);
    set(gcf, 'Name', ['Fit viewer — ' char(fname)]);
end
