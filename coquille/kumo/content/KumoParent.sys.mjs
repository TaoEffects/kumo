// La page a bougé : la fenêtre rafraîchit la lueur sous la barre.
export class KumoParent extends JSWindowActorParent {
  receiveMessage({ name, data }) {
    const navigateur = this.browsingContext.top.embedderElement;
    if (name == "video") return void navigateur?.documentGlobal?.kumo?.video(navigateur);
    navigateur?.documentGlobal?.kumo?.lueur(navigateur, data);
  }
}
