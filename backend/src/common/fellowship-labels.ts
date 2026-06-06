export type UserGender = "male" | "female";

export function siblingLabel(gender?: UserGender | string | null): string {
  if (gender === "male") return "Brother";
  if (gender === "female") return "Sister";
  return "Sibling";
}

export function siblingLabelLower(gender?: UserGender | string | null): string {
  return siblingLabel(gender).toLowerCase();
}
