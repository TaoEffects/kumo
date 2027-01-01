export class KumoVideoParent extends JSWindowActorParent {
  receiveMessage() {
    const navigateur = this.browsingContext.top.embedderElement;
    navigateur?.documentGlobal?.kumo?.video(navigateur);
  }
}
