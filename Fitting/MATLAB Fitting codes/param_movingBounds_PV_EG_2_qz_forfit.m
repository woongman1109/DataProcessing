% ============================================================
%  param_PV.m  —  Pseudo-Voigt 피팅용 파라미터 설정
%  피팅 루프 돌기 전에 run('param_PV.m') 또는 param_PV 로 호출.
%  값만 여기서 바꾸고 다시 부르면 되므로 전체 재실행 불필요.
%
%  피크 파라미터: [Amplitude, Mean, FWHM, eta]  (eta 0=Gauss, 1=Lorentz)
% ============================================================
% [pB]      expScale        slope       linearBG
pB =        [6.9,          4.35,        80          ];
lb_bkg =    [pB(1)*0.2,     pB(2)*0.9,        pB(3)*0.1   ];
ub_bkg =    [pB(1)*5,     8.0,        151   ];

% [pG]      Amplitude   Mean        FWHM        eta   (0=Gauss, 1=Lorentz)
pG1 = [     100,        0.555,       0.14,       0.5     ];
pG2 = [     66,         0.72,       0.21,       0.5     ];
pG3 = [     60,         1.29,       0.23,       0.5     ];
pG4 = [     100,         1.86,       0.25,       0.5     ];
pG_arr = [pG1, pG2, pG3, pG4];
nPeak  = numel(pG_arr)/4;             % 피크 개수 자동 산출 (피크당 4param)
pG_mat = reshape(pG_arr, 4, []).';    % nPeak×4 행렬: 각 행 = [amp, mean, FWHM, eta]

% 피크별 하한/상한 (★ 첫 프레임/고정 기준용 절대값 — 그대로 유지)
lbG1 = [pG1(1)*0.5,     pG1(2)-0.02,    pG1(3)-0.012 ,    0];
lbG2 = [pG2(1)*0.001,   pG2(2)-0.15,    pG2(3)-0.03,     0];
lbG3 = [pG3(1)*0.001,   pG3(2)-0.1,    pG3(3)-0.04,     0.3];
lbG4 = [pG4(1)*0.7,   pG4(2)-0.008,    pG4(3)-0.1,     0.3];
lbG_arr = [lbG1, lbG2, lbG3, lbG4];

ubG1 = [pG1(1)*1e3,     pG1(2)+0.02,    pG1(3)+0.03 ,    0.8];
ubG2 = [pG2(1)*100,       pG2(2)+0.1,     pG2(3)+0.03 ,    1];
ubG3 = [pG3(1)*100,     pG3(2)+0.05,    pG3(3)+0.2 ,    1];
ubG4 = [pG4(1)*1.5,     pG4(2)+0.2,    pG4(3)+0.5 ,    1];
ubG_arr = [ubG1, ubG2, ubG3, ubG4];

% ── ★ 위 값들에서 margin(배율/오프셋)만 자동으로 뽑아냄 ──
% amplitude: 배율(ratio), mean/FWHM: 오프셋(delta), eta: 절대범위 그대로 고정
pG_ampLBratio  = [lbG1(1)/pG1(1), lbG2(1)/pG2(1), lbG3(1)/pG3(1), lbG4(1)/pG4(1)];
pG_ampUBratio  = [ubG1(1)/pG1(1), ubG2(1)/pG2(1), ubG3(1)/pG3(1), ubG4(1)/pG4(1)];
pG_meanLBdelta = [lbG1(2)-pG1(2), lbG2(2)-pG2(2), lbG3(2)-pG3(2), lbG4(2)-pG4(2)];
pG_meanUBdelta = [ubG1(2)-pG1(2), ubG2(2)-pG2(2), ubG3(2)-pG3(2), ubG4(2)-pG4(2)];
pG_fwhmLBdelta = [lbG1(3)-pG1(3), lbG2(3)-pG2(3), lbG3(3)-pG3(3), lbG4(3)-pG4(3)];
pG_fwhmUBdelta = [ubG1(3)-pG1(3), ubG2(3)-pG2(3), ubG3(3)-pG3(3), ubG4(3)-pG4(3)];
pG_etaLB       = [lbG1(4), lbG2(4), lbG3(4), lbG4(4)];
pG_etaUB       = [ubG1(4), ubG2(4), ubG3(4), ubG4(4)];

% Background용 pGB — eta=0 고정(순수 Gaussian). lb=ub=0 으로 자유도 제거
% pGB 여러 개 가능: pGB1, pGB2, ... 를 pGB_arr로 묶어 관리
% [pGB]     Amplitude   Mean    FWHM    eta(고정 0)
pGB1 = [    15,        1.0,    0.9,   0   ];
pGB2 = [    40,       1.35,    0.9,   0   ];
pGB3 = [    50,        1.76,   0.5,   0   ];
pGB_arr = [pGB1, pGB2, pGB3];
nPGB    = numel(pGB_arr)/4;            % pGB 개수 자동 산출

lbGB1 = [pGB1(1)*0.8, pGB1(2)-0.05, pGB1(3)-0.01, 0];
lbGB2 = [pGB2(1)*0.8, pGB2(2)-0.05, pGB2(3)-0.3, 0];
lbGB3 = [pGB3(1)*0.8, pGB3(2)-0.02, pGB3(3)-0.05, 0];
lbGB_arr = [lbGB1, lbGB2, lbGB3];

ubGB1 = [pGB1(1)*3,   pGB1(2)+0.055, pGB1(3)+0.11, 0];
ubGB2 = [pGB2(1)*2,   pGB2(2)+0.03, pGB2(3)+1.0, 0];
ubGB3 = [pGB3(1)*5,   pGB3(2)+0.01, pGB3(3)+0.2, 0];
ubGB_arr = [ubGB1, ubGB2, ubGB3];

% ── ★ pGB margin 추출 (pGB 개수와 무관하게 자동) ──
pGB_mat  = reshape(pGB_arr,  4, []).';   % nPGB×4: 각 행 = [amp, mean, FWHM, eta]
lbGB_mat = reshape(lbGB_arr, 4, []).';
ubGB_mat = reshape(ubGB_arr, 4, []).';
pGB_ampLBratio  = (lbGB_mat(:,1) ./ pGB_mat(:,1)).';
pGB_ampUBratio  = (ubGB_mat(:,1) ./ pGB_mat(:,1)).';
pGB_meanLBdelta = (lbGB_mat(:,2) -  pGB_mat(:,2)).';
pGB_meanUBdelta = (ubGB_mat(:,2) -  pGB_mat(:,2)).';
pGB_fwhmLBdelta = (lbGB_mat(:,3) -  pGB_mat(:,3)).';
pGB_fwhmUBdelta = (ubGB_mat(:,3) -  pGB_mat(:,3)).';
pGB_etaLB       = lbGB_mat(:,4).';
pGB_etaUB       = ubGB_mat(:,4).';

% ── ★ pG 절대 경계: movingBounds 창이 아무리 이동해도 이 범위는 절대 넘지 않음 ──
%            amp    mean    FWHM    eta      (0 / Inf = 제한 없음)
absLBG1 = [  0,     0,      0,      0    ];
absUBG1 = [  Inf,   Inf,    Inf,    Inf  ];
absLBG2 = [  0,     0,      0,      0    ];
absUBG2 = [  Inf,   Inf,    Inf,    Inf  ];
absLBG3 = [  0,     0,      0,      0    ];
absUBG3 = [  Inf,   1.305,    Inf,    Inf  ];
absLBG4 = [  0,     1.815,  0,      0    ];   % pG4 mean만 절대 하한 1.829
absUBG4 = [  Inf,   Inf,    Inf,    Inf  ];
pG_absLB_arr = [absLBG1, absLBG2, absLBG3, absLBG4];
pG_absUB_arr = [absUBG1, absUBG2, absUBG3, absUBG4];

if any(pG_arr < pG_absLB_arr | pG_arr > pG_absUB_arr)
    error('pG 초기값이 절대 경계 밖에 있습니다. absLBG/absUBG 또는 pG 초기값을 확인하세요.');
end

% --------------------------------------- %
% ---- 0인 값과 너무 낮은 이상치 마스킹 ---- %
% ----- n: 윈도우의 반경 -> 한쪽 길이 ------%
n = 50;
window_size = 2*n + 1;

% ------- 초기 Gaussian 마스킹 ------- %
% ----- Gaussian의 exp 흡수 방지 ------%
NOISE_MASK_FACTOR = 1.2;   % 피크 마스킹 범위 : ±NOISE_MASK_FACTOR × FWHM
BKG_MARGIN       = 0.001;  % StepB(2) 배경 파라미터 허용 범위 (±15%)
ForcedUnmask_head = 0.42;
ForcedUnmask_tail = 2.3;

% ── Step 1 하드 마스크: 이 q 구간은 피크 마스크·ForcedUnmask와 상관없이 배경 피팅에서 제외 ──
% 행마다 [시작 q, 끝 q]. 쓰지 않으려면 zeros(0,2)
BKG_HARDMASK = [0.8 2.2];

% ── Step 1 배경 끝부분 처리 (q ≥ ForcedUnmask_tail 구간) ──
TAIL_W        = 1;      % 끝부분 점의 Step1 가중치 (w_bkg 최대값 = 1 기준)
TAIL_CAP      = true;   % Step1 배경이 끝부분 smooth 데이터를 넘으면 b3를 내려 맞춤
TAIL_SMOOTH_N = 9;      % 끝부분 smooth(이동 중앙값) 창 크기 (점 개수)

weight_region_ratio = 0.7; % Step2 피크영역 가중치 폭 (FWHM 기준 배율)