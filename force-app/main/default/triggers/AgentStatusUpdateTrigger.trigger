trigger AgentStatusUpdateTrigger on AgentStatusUpdate__e (after insert) {
    AgentStatusSessionHandler.apply(Trigger.new);
}
