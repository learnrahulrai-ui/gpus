-------------------------------- MODULE Room --------------------------------
(* Who waits for whom? Linux virtio-vsock: net/vmw_vsock/virtio_transport_common.c

   Sender    may have at most Window units on their way:
               today    min(peer_buf_alloc, buf_alloc)       virtio_transport_tx_buf_size()
               before   peer_buf_alloc                       up to Linux 6.18
   Receiver  sleeps in poll(). It is woken only if
               today    rx_bytes >= SO_RCVLOWAT              vsock_data_ready(), virtio_transport_notify_poll_in()
               repair   rx_bytes >= min(SO_RCVLOWAT, Window)
             After each read it tells the sender about new room only if
               free_space < Packet  or  rx_bytes < SO_RCVLOWAT      virtio_transport_stream_do_dequeue()

   All buffer sizes, wake-up marks and read sizes up to Max are tried: TLC picks them in Init.        *)
EXTENDS Naturals

CONSTANTS Max, Total, Packet,
          CapToOwn,   \* TRUE: the sender is Linux since January 2026. FALSE: older, or not Linux
          Repair      \* TRUE: the receiver has the draft patch

VARIABLES rxBuf, txBuf, lowAt, chunk,        \* the setup, does not change
          sent, seenRead,                    \* sender:   tx_cnt, peer_fwd_cnt
          queue, read, told                  \* receiver: rx_bytes, fwd_cnt, last_fwd_cnt
setup == <<rxBuf, txBuf, lowAt, chunk>>
vars  == <<setup, sent, seenRead, queue, read, told>>

Min(a, b) == IF a < b THEN a ELSE b
Window    == IF CapToOwn THEN Min(rxBuf, txBuf) ELSE rxBuf
WakeAt    == IF Repair THEN Min(lowAt, Min(rxBuf, txBuf)) ELSE lowAt

Init == /\ rxBuf \in 1..Max /\ txBuf \in 1..Max /\ chunk \in 1..Max
        /\ lowAt \in 1..rxBuf                \* vsock_set_rcvlowat() refuses more than the own buffer
        /\ sent = 0 /\ seenRead = 0 /\ queue = 0 /\ read = 0 /\ told = 0

Send == /\ sent < Total /\ sent - seenRead < Window
        /\ sent' = sent + 1 /\ queue' = queue + 1
        /\ UNCHANGED <<setup, seenRead, read, told>>

(* When everything was sent, the sender closes its side. That wakes the receiver, too. *)
Read == /\ queue > 0
        /\ queue >= WakeAt \/ sent = Total
        /\ LET n     == Min(chunk, queue)
               delta == read + n - told
               tell  == delta + Packet > rxBuf \/ queue - n < lowAt
           IN /\ queue' = queue - n /\ read' = read + n
              /\ IF tell THEN told' = read + n /\ seenRead' = read + n ELSE UNCHANGED <<told, seenRead>>
        /\ UNCHANGED <<setup, sent>>

Done == read = Total /\ UNCHANGED vars
Next == Send \/ Read \/ Done
Spec == Init /\ [][Next]_vars /\ WF_vars(Send) /\ WF_vars(Read)

RoomIsKept    == queue <= rxBuf              \* never more than the receiver has room for
NoEmptyWakeup == ENABLED Read => queue > 0   \* the repair never wakes the receiver for nothing
AllArrives    == <>(read = Total)            \* nobody waits forever
=============================================================================
