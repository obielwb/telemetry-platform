/** General exploration guidance; these are not measured adjustment effects. */
export type CutAdjustment = {
  title: string;
  result: string;
  critical?: boolean;
};

/** Exploration suggestions without estimated statistical effects. */
export const adjustments: CutAdjustment[] = [
  { title: "Comparar dispositivos", result: "Selecione um modelo e compare com os demais." },
  { title: "Comparar regiões", result: "Consulte cada região usando a mesma janela de tempo." },
  { title: "Comparar versões", result: "Verifique se os dados disponíveis incluem a versão do app." },
];
