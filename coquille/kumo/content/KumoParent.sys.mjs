// La page a bougé : la fenêtre rafraîchit la lueur sous la barre.
export class KumoParent extends JSWindowActorParent {
  receiveMessage({ data }) {
    const navigateur = this.browsingContext.top.embedderElement;
    navigateur?.documentGlobal?.kumo?.lueur(navigateur, data);
  }
}
