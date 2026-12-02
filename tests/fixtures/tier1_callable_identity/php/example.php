<?php

class Base
{
    public function quote(int $value): int
    {
        return 11;
    }
}
class Child extends Base
{
    public function quote(int $value): int
    {
        return 21;
    }
}
