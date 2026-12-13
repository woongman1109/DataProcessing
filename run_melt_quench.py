import os
import glob
import numpy as np
from ase.io import read, write
from ase.md.langevin import Langevin
from ase.md.npt import NPT
from ase.md.velocitydistribution import MaxwellBoltzmannDistribution
from ase.optimize import FIRE
from ase import units
from chgnet.model.dynamics import CHGNetCalculator

# DLL 충돌 방지 설정
os.environ["KMP_DUPLICATE_LIB_OK"] = "TRUE"

# =========================================================
# 1. 바탕화면에서 CIF 파일 자동 검색 및 로드
# =========================================================
user_home = os.path.expanduser("~")
search_paths = [
    os.path.join(user_home, "Desktop"),
    os.path.join(user_home, "OneDrive", "Desktop"),
    os.path.join(user_home, "OneDrive", "바탕 화면"),
    os.path.join(user_home, "바탕 화면"),
    os.getcwd()
]

target_file = None
save_dir = os.path.join(user_home, "Desktop")

for path in search_paths:
    found_files = glob.glob(os.path.join(path, "*TeO2*.cif")) + glob.glob(os.path.join(path, "amorphous*.cif"))
    if found_files:
        target_file = found_files[0]
        save_dir = path
        break

if target_file is None:
    raise FileNotFoundError("바탕화면에서 TeO2 CIF 파일을 찾을 수 없습니다.")

print(f">> 실제 감지된 파일 경로: {target_file}")
atoms = read(target_file)
atoms.pbc = True

print(f">> 로드 완료!")
print(f"   - 총 원자 수: {len(atoms)}개")
print(f"   - 화학 조성: {atoms.get_chemical_formula()}")
print(f"   - 초기 부피: {atoms.get_volume():.2f} Å³")

# =========================================================
# 2. AI 포텐셜(CHGNet) 연결 및 초기 원자 겹침 완화
# =========================================================
print("\n[초기 단계] CHGNet AI 포텐셜 로드 및 원자 겹침 완화 중...")
atoms.set_calculator(CHGNetCalculator())
pre_opt = FIRE(atoms)
pre_opt.run(fmax=2.0, steps=100)

# =========================================================
# 3. [Stage 1] 2000 K 고온 평형화 (NVT, 2.5 ps, dt = 5 fs)
# =========================================================
print("\n[Stage 1] 2000 K NVT 액체 평형화 시작 (2.5 ps)...")
MaxwellBoltzmannDistribution(atoms, temperature_K=2000)
dyn_nvt_2000 = Langevin(atoms, timestep=5.0 * units.fs, temperature_K=2000, friction=0.01)
dyn_nvt_2000.run(500)

# =========================================================
# 4. [Stage 2] 1500 K -> 1200 K 급랭 (NVT, 10 ps, dt = 1 fs)
# =========================================================
print("\n[Stage 2] 1500 K -> 1200 K 급랭 시작 (10 ps)...")
MaxwellBoltzmannDistribution(atoms, temperature_K=1500)
dyn_nvt_quench = Langevin(atoms, timestep=1.0 * units.fs, temperature_K=1500, friction=0.01)

temp_ramp_s2 = np.linspace(1500, 1200, 50)
for T in temp_ramp_s2:
    dyn_nvt_quench.temp = T
    dyn_nvt_quench.run(200)

# =========================================================
# 5. [Stage 3] 1200 K -> 10 K 냉각 및 부피 완화 (NPT, 40 ps, dt = 1 fs)
# =========================================================
print("\n[Stage 3] 1200 K -> 10 K NPT 냉각 및 밀도 완화 (40 ps)...")
dyn_npt = NPT(
    atoms,
    timestep=1.0 * units.fs,
    temperature_K=1200,
    externalstress=0.0,
    ttime=25.0 * units.fs,
    pfactor=75.0 * units.fs,
    mask=(1, 1, 1)
)

temp_ramp_s3 = np.linspace(1200, 10, 200)
for T in temp_ramp_s3:
    dyn_npt.set_temperature(temperature_K=T)
    dyn_npt.run(200)

# =========================================================
# 6. [Stage 4] 0 K 최종 구조 최적화 & 바탕화면에 저장
# =========================================================
print("\n[Stage 4] 0 K 최종 구조 최적화 (0.03 eV/Å 수렴)...")
relax = FIRE(atoms)
relax.run(fmax=0.03)

output_file = os.path.join(save_dir, "output_quenched.cif")
write(output_file, atoms)

print(f"\n🎉 급랭 시뮬레이션 완료!")
print(f">> 결과 파일 생성됨: {output_file}")
print(f"   - 최종 부피: {atoms.get_volume():.2f} Å³")