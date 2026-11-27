trigger AgentStatusUpdateTrigger on AgentStatusUpdate__e (after insert) {
    AgentStatusUpdateEventHandler.process(Trigger.new);
}